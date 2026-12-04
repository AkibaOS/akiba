//! Serve Keyboard Requests For The Launch Owner

const data = @import("sdk").entry.record.data;
const inbox = @import("service/inbox.zig");
const lease = @import("sdk").device.lease;
const note = @import("sdk").device.constants.note;

const Note = @import("sdk").device.types.note.Note;
const Status = @import("sdk").invocation.types.protocol.Status;

export const akiba_driver: Note linksection(note.SECTION) = Note.init(lease.offer(.Keyboard));

pub fn main() noreturn {
    const launch = data.current() orelse inbox.stop(@intFromEnum(Status.InvalidArgument));
    if (launch.LauncherID == 0) inbox.stop(@intFromEnum(Status.InvalidArgument));
    inbox.listen(launch.LauncherID, akiba_driver.offer());
}
