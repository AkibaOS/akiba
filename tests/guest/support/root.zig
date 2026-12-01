//! Pre Activation Owned Root Allocation Rollback Checks

const std = @import("std");

const allocation = @import("tests").guest.support.allocation;
const bootstrapwire = @import("tests").phase.strings.bootstrap;
const cancellation = @import("tests").guest.support.cancellation;
const common = @import("common");
const cpu = @import("asm").cpu;
const kagami = @import("mirai").kagami;
const labels = @import("tests").guest.strings.tables;
const memory = @import("mirai").boot.sequence.memory;
const pmm = @import("mirai").pmm;
const retirement = @import("mirai").boot.retirement;
const screen = @import("tests").guest.screen.control;
const serial = @import("mirai").drivers.serial.write;
const types = @import("mirai").boot.types;
const zones = @import("mirai").memory.zone.bootstrap;

const BootInfo = types.sequence.info.BootInfo;
const Range = pmm.types.storage.layout.Range;
const Reclaimed = types.retirement.reclaimed.Reclaimed;
const sizes = common.constants.memory.sizes;

var completed: bool = false;
var retirement_checked: bool = false;

pub fn checkZoneRollback() void {
    defer allocation.clear();
    const before = pmm.state.getStatistics();
    const search_start = pmm.state.getState().SearchStart;
    for (0..2) |budget| {
        allocation.arm(budget);
        if (zones.init()) |_| {
            @panic(labels.ZONE_SEED_ROLLBACK);
        } else |failure| {
            if (failure != error.OutOfMemory or zones.isInitialized() or
                !std.meta.eql(before, pmm.state.getStatistics()) or search_start != pmm.state.getState().SearchStart)
                @panic(labels.ZONE_SEED_ROLLBACK);
        }
    }
}

pub fn run(info: *const BootInfo) void {
    defer allocation.clear();
    completed = false;
    serial.printf(bootstrapwire.ROLLBACK_BEGIN, .{});
    if (screen.bootBegin()) serial.printf(bootstrapwire.ROLLBACK_CLOCK, .{});
    cancellation.earlyCheckpoint();
    mustRefuseRetirement(info);
    const warm = prepare(info) catch @panic(labels.EARLY_FAILURE);
    abortWithoutAllocating(warm);

    const before = pmm.state.getStatistics();
    const search = pmm.state.getState().SearchStart;
    const previous = cpu.control.readCR3();
    allocation.measure();
    const sample = prepare(info) catch @panic(labels.EARLY_FAILURE);
    const expected = allocation.measured() orelse @panic(labels.EARLY_FAILURE);
    abortWithoutAllocating(sample);
    if (expected <= 2 or previous != cpu.control.readCR3() or search != pmm.state.getState().SearchStart or
        !std.meta.eql(before, pmm.state.getStatistics())) @panic(labels.EARLY_FAILURE);
    serial.printf(bootstrapwire.ROLLBACK_SCHEDULE, .{expected});
    screen.bootExpected(expected);
    cancellation.earlyCheckpoint();

    for (0..expected) |budget| {
        allocation.arm(budget);
        if (prepare(info)) |prepared| {
            abortWithoutAllocating(prepared);
            @panic(labels.EARLY_FAILURE);
        } else |failure| {
            allocation.clear();
            if (failure != error.OutOfMemory or previous != cpu.control.readCR3() or search != pmm.state.getState().SearchStart or
                !std.meta.eql(before, pmm.state.getStatistics())) @panic(labels.EARLY_FAILURE);
            screen.bootCheckpoint(budget + 1);
            cancellation.earlyCheckpoint();
        }
    }

    allocation.arm(expected);
    const prepared = prepare(info) catch @panic(labels.EARLY_FAILURE);
    allocation.arm(0);
    const valid = prepared.TableCount == prepared.Kagami.TablePages and
        prepared.TableCount != 0 and prepared.StackCount != 0 and kagami.tables.ownership.reset(&prepared.Kagami);
    abortWithoutAllocating(prepared);
    if (!valid or prepared.Phase != .Empty or prepared.TableCount != 0 or prepared.StackCount != 0 or
        prepared.Kagami.Frames != null or prepared.Kagami.TablePages != 0 or
        previous != cpu.control.readCR3() or search != pmm.state.getState().SearchStart or
        !std.meta.eql(before, pmm.state.getStatistics())) @panic(labels.EARLY_FAILURE);
    completed = true;
    serial.printf(bootstrapwire.ROLLBACK_VERIFIED, .{expected});
    serial.printf(bootstrapwire.ROLLBACK_COMPLETE, .{});
}

fn prepare(info: *const BootInfo) kagami.errors.bootstrap.preparation.BootError!*kagami.types.prepared.PreparedRoot {
    return kagami.bootstrap.prepareObserved(info, screen.bootPulse);
}

fn abortWithoutAllocating(prepared: *kagami.types.prepared.PreparedRoot) void {
    allocation.arm(0);
    kagami.bootstrap.abort(prepared);
    allocation.clear();
}

pub fn retire(info: *const BootInfo) ?Reclaimed {
    defer allocation.clear();
    allocation.arm(0);
    const owned = info.Retirement orelse @panic(labels.RETIREMENT_FAILURE);
    const node = @constCast(retirement.layout.ledger(owned.Tables.LedgerPhysical));
    if (owned.Tables.ChildFrames < 2 or !allReserved(info)) @panic(labels.RETIREMENT_FAILURE);
    const second = if (node.Count > 1) &node.Frames[1] else &@constCast(retirement.layout.ledger(node.NextPhysical)).Frames[0];
    const frame = second.*;
    second.* = node.Frames[0];
    mustRefuseRetirement(info);
    second.* = frame;
    if (!allReserved(info)) @panic(labels.RETIREMENT_FAILURE);

    node.MapPages += 1;
    mustRefuseRetirement(info);
    node.MapPages -= 1;
    refuseDisconnectedGraph(info);

    var overlapping = info.*;
    overlapping.Retirement.?.Parameters = owned.Map;
    mustRefuseRetirement(&overlapping);
    var foreign = info.*;
    const image = info.KernelPhysicalBase / sizes.PAGE_SIZE;
    foreign.Retirement.?.Parameters = .{ .Start = image, .End = image + 1 };
    mustRefuseRetirement(&foreign);
    if (!allReserved(info)) @panic(labels.RETIREMENT_FAILURE);

    const keep = retirement.layout.retainedWindows(info);
    var expected: u64 = 0;
    const manager = pmm.state.getState();
    var earliest = manager.SearchStart;
    for (owned.fixed()) |range| expected += countEligible(range, &keep, &earliest);
    var physical = owned.Tables.LedgerPhysical;
    while (physical != 0) {
        const chunk = retirement.layout.ledger(physical);
        expected += countEligible(single(physical), &keep, &earliest);
        for (chunk.Frames[0..chunk.Count]) |child| expected += countEligible(single(child), &keep, &earliest);
        physical = chunk.NextPhysical;
    }
    const firmware_keep = keep ++ .{retirement.layout.kernelRange(info)};
    var first_firmware = manager.Index.PhysicalPages;
    const firmware = firmwareState(info, &firmware_keep, false, &first_firmware);
    if (firmware != 0) refuseLiveFrame(info, first_firmware);
    const before = pmm.state.getStatistics();
    const reclaimed = memory.retire(info) orelse return null;
    const after = pmm.state.getStatistics();
    const pages = reclaimed.Loader + reclaimed.BootServices;
    if (reclaimed.Loader != expected or reclaimed.BootServices != firmware or
        manager.SearchStart != @min(earliest, first_firmware) or
        after.FreePages != before.FreePages + pages or after.ReservedPages + pages != before.ReservedPages or
        after.UsedPages != before.UsedPages or after.TotalPages != before.TotalPages or
        after.MetadataPages != before.MetadataPages or after.MetadataBytes != before.MetadataBytes or
        !expectedRoles(single(frame), &keep) or !expectedRoles(single(owned.Tables.LedgerPhysical), &keep) or
        !pmm.state.isAllocated(info.PML4Physical) or pmm.state.getRole(info.KernelPhysicalBase) == .Free)
        @panic(labels.RETIREMENT_FAILURE);
    for (owned.fixed()) |range| {
        if (!expectedRoles(range, &keep)) @panic(labels.RETIREMENT_FAILURE);
    }
    _ = firmwareState(info, &firmware_keep, true, &first_firmware);
    mustRefuseRetirement(info);
    allocation.clear();
    checkAllocatorReuse(info.LoaderPML4Physical, &keep);
    if (firmware != 0) checkAllocatorReuse(first_firmware * sizes.PAGE_SIZE, &firmware_keep);
    retirement_checked = true;
    return reclaimed;
}

fn firmwareState(info: *const BootInfo, keep: []const Range, reclaimed: bool, earliest: *u64) u64 {
    const limit = info.PhysmapSize / sizes.PAGE_SIZE;
    var count: u64 = 0;
    for (info.MemoryMap) |region| {
        if (region.RegionType != .BootServices) continue;
        const start = region.BaseAddress / sizes.PAGE_SIZE;
        if (start >= limit) break;
        const range: Range = .{ .Start = start, .End = @min(limit, region.endAddress() / sizes.PAGE_SIZE) };
        if (reclaimed) {
            if (!expectedRoles(range, keep)) @panic(labels.RETIREMENT_FAILURE);
        } else if (!pmm.storage.access.matches(pmm.state.getState().Index, range.Start, range.End, .Reserved)) {
            @panic(labels.RETIREMENT_FAILURE);
        }
        count += countEligible(range, keep, earliest);
    }
    return count;
}

fn refuseLiveFrame(info: *const BootInfo, page: u64) void {
    const index = pmm.state.getState().Index;
    const range: Range = .{ .Start = page, .End = page + 1 };
    pmm.storage.access.assign(index, range, .Allocated);
    defer pmm.storage.access.assign(index, range, .Reserved);
    mustRefuseRetirement(info);
    if (pmm.storage.access.read(index, page) != .Allocated or !allReserved(info)) @panic(labels.RETIREMENT_FAILURE);
}

fn checkAllocatorReuse(physical: u64, keep: []const Range) void {
    const page = physical / sizes.PAGE_SIZE;
    if (!eligible(page, keep)) return;
    const manager = pmm.state.getState();
    const search = manager.SearchStart;
    defer manager.SearchStart = search;
    const before = pmm.state.getStatistics();
    manager.SearchStart = page;
    const reused = pmm.allocate.single.allocatePage() catch @panic(labels.RETIREMENT_FAILURE);
    if (reused != physical or !pmm.state.isAllocated(reused) or !pmm.free.single.releasePage(reused) or
        !std.meta.eql(before, pmm.state.getStatistics())) @panic(labels.RETIREMENT_FAILURE);
}

fn refuseDisconnectedGraph(info: *const BootInfo) void {
    const address = common.constants.memory.layout.PHYSMAP_BASE + info.LoaderPML4Physical;
    const entries: *[sizes.ENTRIES_PER_PAGE_TABLE]u64 = @ptrFromInt(address);
    for (entries) |*entry| {
        if (entry.* & common.constants.paging.flags.PRESENT == 0) continue;
        const original = entry.*;
        entry.* = 0;
        defer entry.* = original;
        mustRefuseRetirement(info);
        return;
    }
    @panic(labels.RETIREMENT_FAILURE);
}

fn single(physical: u64) Range {
    const page = physical / sizes.PAGE_SIZE;
    return .{ .Start = page, .End = page + 1 };
}

fn eligible(page: u64, keep: []const Range) bool {
    for (keep) |window| {
        if (page >= window.Start and page < window.End) return false;
    }
    return true;
}

fn countEligible(range: Range, keep: []const Range, earliest: *u64) u64 {
    var count: u64 = 0;
    for (range.Start..range.End) |page| {
        if (!eligible(page, keep)) continue;
        earliest.* = @min(earliest.*, page);
        count += 1;
    }
    return count;
}

fn expectedRoles(range: Range, keep: []const Range) bool {
    for (range.Start..range.End) |page| {
        const role: pmm.types.storage.layout.Role = if (eligible(page, keep)) .Free else .Reserved;
        if (pmm.state.getRole(page * sizes.PAGE_SIZE) != role) return false;
    }
    return true;
}

fn allReserved(info: *const BootInfo) bool {
    const owned = info.Retirement orelse return false;
    const index = pmm.state.getState().Index;
    for (owned.fixed()) |range| {
        if (!pmm.storage.access.matches(index, range.Start, range.End, .Reserved)) return false;
    }
    var physical = owned.Tables.LedgerPhysical;
    while (physical != 0) {
        if (pmm.state.getRole(physical) != .Reserved) return false;
        const node = retirement.layout.ledger(physical);
        for (node.Frames[0..node.Count]) |frame| {
            if (pmm.state.getRole(frame) != .Reserved) return false;
        }
        physical = node.NextPhysical;
    }
    return true;
}

fn mustRefuseRetirement(info: *const BootInfo) void {
    const before = pmm.state.getStatistics();
    const search = pmm.state.getState().SearchStart;
    if (memory.retire(info) != null or search != pmm.state.getState().SearchStart or
        !std.meta.eql(before, pmm.state.getStatistics())) @panic(labels.RETIREMENT_FAILURE);
}

pub fn passed() bool {
    return completed;
}

pub fn retirementPassed() bool {
    return retirement_checked;
}
