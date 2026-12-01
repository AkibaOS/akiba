//! Launch A Configured Service Through The Installed Weaver

const codec = @import("shared").launch.service.request;
const defaults = @import("pulse").world.constants.defaults;
const invoke = @import("shared").invocation.call.native;
const letters = @import("shared").launch.constants.service.postman;
const limits = @import("sdk").postman.constants.protocol;
const service = @import("pulse").supervision.client.service;

const Call = @import("sdk").postman.types.call.Call;
const Header = @import("sdk").postman.types.letter.Header;
const Job = @import("pulse").world.types.parse.document.Job;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start(weaver: u64, job: Job) !u64 {
    if (job.Admission != .Launch) return error.LaunchFailed;
    var buffer: [limits.MAX_PAYLOAD_BYTES]u8 = undefined;
    const payload = (if (job.InstanceID) |selected|
        codec.encodeAttached(&buffer, selected, job.Binary, job.Parameters)
    else
        codec.encode(&buffer, job.Binary, job.Parameters)) orelse return error.TooLarge;
    var child: u64 = 0;
    var header: Header = undefined;
    const descriptor: Call = .{
        .Destination = weaver,
        .Type = if (job.InstanceID != null) letters.DRIVER else letters.SERVICE,
        .Request = @intFromPtr(payload.ptr),
        .RequestLength = payload.len,
        .Reply = @intFromPtr(&child),
        .ReplyCapacity = @sizeOf(u64),
        .Metadata = @intFromPtr(&header),
    };
    const response = invoke.call(.CallTimed, @intFromPtr(&descriptor), defaults.LAUNCH_TICKS, 0, 0);
    const interrupted = response.Status == @intFromEnum(Status.TimedOut) or response.Status == @intFromEnum(Status.PeerGone);
    if (interrupted and response.Value != 0) {
        try service.terminate(response.Value);
        if (!service.wait(response.Value, defaults.LAUNCH_TICKS)) return error.ShutdownFailed;
        try service.collect(response.Value);
    }
    if (response.Status != @intFromEnum(Status.Success) or response.Value != @sizeOf(u64) or child == 0 or
        header.Sender != weaver or header.Type != letters.STARTED or header.Length != @sizeOf(u64) or header.ReplyTicket != 0)
        return error.LaunchFailed;
    return child;
}
