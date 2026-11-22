//! Launch A Configured Service Through The Installed Weaver

const catalog = @import("pulse").devices.catalog.install;
const codec = @import("shared").launch.service.request;
const defaults = @import("pulse").world.constants.defaults;
const inventory = @import("pulse").supervision.client.inventory;
const invoke = @import("shared").invocation.call.native;
const letters = @import("shared").launch.constants.service.postman;
const limits = @import("shared").persona.constants.postman;
const service = @import("pulse").supervision.client.service;

const Call = @import("shared").persona.types.call.Call;
const Catalog = @import("pulse").devices.types.catalog.records.Catalog;
const Header = @import("shared").persona.types.letter.Header;
const Job = @import("pulse").world.types.parse.document.Job;
const Status = @import("shared").persona.types.invocation.Status;

pub fn start(weaver: u64, job: Job, installed: *const Catalog) !u64 {
    if (job.Admission != .Launch) return error.LaunchFailed;
    var identity = job.Binary;
    var instance = job.InstanceID;
    if (job.Device) |legacy| {
        if (instance != null) return error.LaunchFailed;
        instance = try inventory.matchLegacy(legacy);
        identity = try catalog.matching(installed, legacy);
    }
    var buffer: [limits.MAX_PAYLOAD_BYTES]u8 = undefined;
    const payload = (if (instance) |selected|
        codec.encodeAttached(&buffer, selected, identity, job.Parameters)
    else
        codec.encode(&buffer, identity, job.Parameters)) orelse return error.TooLarge;
    var child: u64 = 0;
    var header: Header = undefined;
    const descriptor: Call = .{
        .Destination = weaver,
        .Type = if (instance != null) letters.DRIVER else letters.LAUNCH,
        .Request = @intFromPtr(payload.ptr),
        .RequestLength = payload.len,
        .Reply = @intFromPtr(&child),
        .ReplyCapacity = @sizeOf(u64),
        .Metadata = @intFromPtr(&header),
    };
    const response = invoke.call(.CallTimed, @intFromPtr(&descriptor), defaults.LAUNCH_TICKS, 0, 0);
    if (response.Status == @intFromEnum(Status.TimedOut) and response.Value != 0) {
        try service.terminate(response.Value);
        if (!service.wait(response.Value, defaults.LAUNCH_TICKS)) return error.ShutdownFailed;
        try service.collect(response.Value);
    }
    if (response.Status != @intFromEnum(Status.Success) or response.Value != @sizeOf(u64) or child == 0 or
        header.Sender != weaver or header.Type != letters.STARTED or header.Length != @sizeOf(u64) or header.ReplyTicket != 0)
        return error.LaunchFailed;
    return child;
}
