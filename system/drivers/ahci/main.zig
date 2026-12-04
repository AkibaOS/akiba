//! Open The Assigned AHCI Device And Serve Requests

const data = @import("sdk").entry.record.data;
const disk = @import("device/disk.zig");
const lease = @import("sdk").device.lease;
const note = @import("sdk").device.constants.note;
const service = @import("service/inbox.zig");

const Note = @import("sdk").device.types.note.Note;
const Status = @import("sdk").invocation.types.protocol.Status;

export const akiba_driver: Note linksection(note.SECTION) = Note.init(lease.offer(.Block));

pub fn main() noreturn {
    const launch = data.current() orelse service.stop(@intFromEnum(Status.InvalidArgument));
    if (launch.LauncherID == 0) service.stop(@intFromEnum(Status.InvalidArgument));
    const volume = disk.verify() catch service.stop(@intFromEnum(Status.InvalidState));
    service.listen(volume, launch.LauncherID, akiba_driver.offer());
}
