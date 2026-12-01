//! Allocation-Free Commit Of Verified Retired Boot Frames

const common = @import("common");
const geometry = @import("mirai").boot.retirement.layout;
const limits = @import("shared").boot.constants.retirement;
const pmm = @import("mirai").pmm;
const types = @import("mirai").boot.types;
const walk = @import("mirai").boot.retirement.walk;

const BootInfo = types.sequence.info.BootInfo;
const Footprint = types.retirement.footprint.Footprint;
const Index = pmm.types.storage.layout.Index;
const MemoryRegion = pmm.types.region.MemoryRegion;
const Range = pmm.types.storage.layout.Range;
const Reclaimed = types.retirement.reclaimed.Reclaimed;
const State = pmm.types.state.allocator.State;
const access = pmm.storage.access;
const sizes = common.constants.memory.sizes;

pub fn from(manager: *State, info: *const BootInfo) ?Reclaimed {
    const owned = info.Retirement orelse return null;
    const index = manager.Index;
    const fixed = owned.fixed();
    if (index.PhysicalPages != info.PhysmapSize / sizes.PAGE_SIZE) return null;
    for (fixed) |range| {
        if (range.Start >= range.End or range.End > index.PhysicalPages or
            !access.matches(index, range.Start, range.End, .Reserved)) return null;
    }
    if (!geometry.validate(info, index)) return null;
    const keep = geometry.retainedWindows(info);
    const firmware_keep = keep ++ .{geometry.kernelRange(info)};
    const services = verifyServices(index, info.MemoryMap, &firmware_keep) orelse return null;
    const ledger_pages = owned.Tables.ChildFrames / limits.LEDGER_CAPACITY +
        @intFromBool(owned.Tables.ChildFrames % limits.LEDGER_CAPACITY != 0);
    var pages = ledger_pages + owned.Tables.ChildFrames;
    for (fixed) |range| pages += range.End - range.Start;
    if (services + pages > manager.Statistics.ReservedPages) return null;

    var committed = false;
    defer if (!committed) restoreMarks(index, owned);
    for (fixed) |range| {
        if (!mark(index, range)) return null;
    }
    var remaining = owned.Tables.ChildFrames;
    var physical = owned.Tables.LedgerPhysical;
    while (remaining != 0) {
        if (!mark(index, single(physical))) return null;
        const node = geometry.ledger(physical);
        for (node.Frames[0..node.Count]) |frame| {
            if (!mark(index, single(frame))) return null;
        }
        remaining -= node.Count;
        physical = node.NextPhysical;
    }

    for (fixed[1..]) |range| unmark(index, range);
    remaining = owned.Tables.ChildFrames;
    physical = owned.Tables.LedgerPhysical;
    while (remaining != 0) {
        const node = geometry.ledger(physical);
        unmark(index, single(physical));
        remaining -= node.Count;
        physical = node.NextPhysical;
    }
    if (!walk.exact(owned, info.PhysmapSize, index, consumeTableMark)) return null;

    committed = true;
    publishServices(manager, info.MemoryMap, &firmware_keep);
    var released: u64 = 0;
    remaining = owned.Tables.ChildFrames;
    physical = owned.Tables.LedgerPhysical;
    while (remaining != 0) {
        const node = geometry.ledger(physical);
        const next = node.NextPhysical;
        for (node.Frames[0..node.Count]) |frame| released += publish(manager, single(frame), &keep);
        remaining -= node.Count;
        released += publish(manager, single(physical), &keep);
        physical = next;
    }
    for (fixed) |range| released += publish(manager, range, &keep);
    return .{ .Loader = released, .BootServices = services };
}

fn single(physical: u64) Range {
    const page = physical / sizes.PAGE_SIZE;
    return .{ .Start = page, .End = page + 1 };
}

fn mark(index: Index, range: Range) bool {
    if (!access.matches(index, range.Start, range.End, .Reserved)) return false;
    access.assign(index, range, .Retiring);
    return true;
}

fn unmark(index: Index, range: Range) void {
    if (access.matches(index, range.Start, range.End, .Retiring)) access.assign(index, range, .Reserved);
}

fn consumeTableMark(index: Index, page: u64) bool {
    if (access.read(index, page) != .Retiring) return false;
    access.assign(index, .{ .Start = page, .End = page + 1 }, .Reserved);
    return true;
}

fn restoreMarks(index: Index, owned: Footprint) void {
    for (owned.fixed()) |range| unmark(index, range);
    var remaining = owned.Tables.ChildFrames;
    var physical = owned.Tables.LedgerPhysical;
    while (remaining != 0) {
        const node = geometry.ledger(physical);
        for (node.Frames[0..node.Count]) |frame| unmark(index, single(frame));
        unmark(index, single(physical));
        remaining -= node.Count;
        physical = node.NextPhysical;
    }
}

fn serviceRange(region: MemoryRegion, limit: u64) ?Range {
    const start = region.BaseAddress / sizes.PAGE_SIZE;
    if (region.RegionType != .BootServices or start >= limit) return null;
    return .{ .Start = start, .End = @min(limit, region.endAddress() / sizes.PAGE_SIZE) };
}

fn verifyServices(index: Index, regions: []const MemoryRegion, keep: []const Range) ?u64 {
    var pages: u64 = 0;
    for (regions) |region| {
        var remaining = serviceRange(region, index.PhysicalPages) orelse continue;
        while (geometry.nextUnretained(&remaining, keep)) |span| {
            if (!access.matches(index, span.Start, span.End, .Reserved)) return null;
            pages += span.End - span.Start;
        }
    }
    return pages;
}

fn publishServices(manager: *State, regions: []const MemoryRegion, keep: []const Range) void {
    for (regions) |region| {
        const range = serviceRange(region, manager.Index.PhysicalPages) orelse continue;
        _ = publish(manager, range, keep);
    }
}

fn publish(manager: *State, range: Range, keep: []const Range) u64 {
    var released: u64 = 0;
    var remaining = range;
    while (geometry.nextUnretained(&remaining, keep)) |span| {
        const count = span.End - span.Start;
        access.assign(manager.Index, span, .Free);
        manager.Statistics.FreePages += count;
        manager.Statistics.ReservedPages -= count;
        manager.SearchStart = @min(manager.SearchStart, span.Start);
        released += count;
    }
    return released;
}
