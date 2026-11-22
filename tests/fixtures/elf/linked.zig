//! Installed Ordinary Main With A Real Shared Library Dependency

const inputs = @import("tests").fixtures.constants.linked;
const invoke = @import("sdk").invocation.call.native;
const startup = @import("sdk").entry.record.data;

const Header = @import("sdk").postman.types.letter.Header;
const Status = @import("sdk").invocation.types.protocol.Status;

extern fn linked_step() callconv(.c) u64;

pub fn main() void {
    const record = startup.current() orelse fail();
    const result = linked_step();
    var header: Header = undefined;
    var empty: [1]u8 = undefined;
    const received = invoke.call(.Receive, @intFromPtr(&empty), empty.len, @intFromPtr(&header), 0);
    if (received.Status != @intFromEnum(Status.Success) or received.Value != 0 or header.Length != 0 or
        header.Type != inputs.RELEASE or header.Sender != record.LauncherID or header.ReplyTicket == 0) fail();
    const replied = invoke.call(.Reply, header.ReplyTicket, @intFromPtr(&result), @sizeOf(u64), inputs.RETURNING);
    if (replied.Status != @intFromEnum(Status.Success)) fail();
}

fn fail() noreturn {
    _ = invoke.call(.Exit, @intFromEnum(Status.InvalidReply), 0, 0, 0);
    @trap();
}
