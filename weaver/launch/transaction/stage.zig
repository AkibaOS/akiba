//! Copy And Seal A Private Linked Draft Before Start

const launch = @import("weaver").launch;
const shared = @import("shared").launch;
const records = @import("sdk").entry.record.wire;
const sizes = @import("common").constants.memory.sizes;
const weaver = @import("weaver");

const Cache = launch.types.cache.state.Cache;
const Channel = launch.types.request.Channel;
const Key = launch.types.cache.key.Key;
const Options = launch.types.request.Options;
const Plan = weaver.link.types.link.Plan;
const RequestError = launch.errors.request.RequestError;
const Spans = launch.types.request.Spans;
const wire = shared.types.provision;

pub fn stage(channel: Channel, plan: *const Plan, options: Options, spans: Spans, boundary: usize) RequestError!u64 {
    try image(channel, plan, options.Cache, boundary);
    const stack_end = options.StackBase + spans.StackLength;
    var address = options.StackBase;
    while (address < stack_end) : (address += sizes.PAGE_SIZE) {
        _ = try invoke(channel, .Allocate, address, .ReadOnly);
        _ = try invoke(channel, .Seal, address, .ReadWrite);
    }
    try record(channel, options, spans);
    const request: wire.Start = .{
        .Entry = plan.Placement.Executable.Image.Entry,
        .StackBase = options.StackBase,
        .StackLength = spans.StackLength,
        .Record = options.RecordBase,
    };
    return invoke(channel, .Start, @intFromPtr(&request), .ReadOnly);
}

pub fn invoke(channel: Channel, operation: wire.Operation, argument: u64, protection: wire.Protection) RequestError!u64 {
    const result = channel.Invoke(channel.Context, channel.Ticket, operation, argument, protection);
    if (result.Status != shared.constants.provision.SUCCESS) return error.ProvisionRefused;
    return result.Value;
}

fn image(channel: Channel, plan: *const Plan, cache: ?*Cache, boundary: usize) RequestError!void {
    var bytes: [sizes.PAGE_SIZE]u8 = undefined;
    var stream: weaver.stage.types.page.stream.Stream = .{ .Link = plan };
    while (weaver.stage.page.next.next(&stream, &bytes)) |page| {
        const protection: wire.Protection = switch (page.Access) {
            .ReadOnly => .ReadOnly,
            .ReadWrite => .ReadWrite,
            .ReadExecute => .ReadExecute,
        };
        var remember: ?Key = null;
        if (cache) |cache_store| {
            if (page.ImmutableLibrary and protection != .ReadWrite) {
                const identity = launch.cache.key(&bytes, protection);
                if (cache_store.Entries.getIndex(identity)) |index| {
                    if (index < boundary) {
                        const request: wire.AttachVerified = .{
                            .Handle = cache_store.Entries.values()[index],
                            .Address = page.Address,
                            .Source = @intFromPtr(&bytes),
                        };
                        _ = try invoke(channel, .AttachVerified, @intFromPtr(&request), protection);
                        continue;
                    }
                } else {
                    remember = identity;
                }
            }
        }
        _ = try invoke(channel, .Allocate, page.Address, .ReadOnly);
        try copy(channel, page.Address, &bytes);
        _ = try invoke(channel, .Seal, page.Address, protection);
        if (remember) |identity| {
            const cache_store = cache.?;
            try cache_store.Entries.ensureUnusedCapacity(cache_store.Allocator, 1);
            const handle = try invoke(channel, .Retain, page.Address, .ReadOnly);
            if (handle == 0) return error.InvalidTemplateHandle;
            cache_store.Entries.putAssumeCapacityNoClobber(identity, handle);
        }
    }
}

fn record(channel: Channel, options: Options, spans: Spans) RequestError!void {
    var address = spans.Record.Start;
    while (address < spans.Record.End) : (address += sizes.PAGE_SIZE) _ = try invoke(channel, .Allocate, address, .ReadOnly);
    const header = records.encode(options.Identity.len, options.Parameters.len, options.LauncherID);
    const identity = spans.Record.Start + header.len;
    try copy(channel, spans.Record.Start, &header);
    try copy(channel, identity, options.Identity);
    try copy(channel, identity + options.Identity.len, options.Parameters);
    address = spans.Record.Start;
    while (address < spans.Record.End) : (address += sizes.PAGE_SIZE) _ = try invoke(channel, .Seal, address, .ReadOnly);
}

fn copy(channel: Channel, destination: u64, bytes: []const u8) RequestError!void {
    var offset: usize = 0;
    while (offset < bytes.len) {
        const length = @min(sizes.PAGE_SIZE, bytes.len - offset);
        const descriptor: wire.Load = .{
            .Destination = destination + offset,
            .Source = @intFromPtr(bytes[offset..].ptr),
            .Length = length,
        };
        _ = try invoke(channel, .Load, @intFromPtr(&descriptor), .ReadOnly);
        offset += length;
    }
}
