//! Serve Keyboard Requests For The Launch Owner

const data = @import("sdk").entry.record.data;
const inbox = @import("keyboard").service.inbox;

const Status = @import("shared").invocation.types.protocol.Status;

pub fn main() noreturn {
    const launch = data.current() orelse inbox.stop(@intFromEnum(Status.InvalidArgument));
    if (launch.LauncherID == 0) inbox.stop(@intFromEnum(Status.InvalidArgument));
    inbox.listen(launch.LauncherID);
}
