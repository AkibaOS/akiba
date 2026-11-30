//! Open The Assigned AHCI Device And Serve Requests

const data = @import("sdk").entry.record.data;
const disk = @import("ahci").device.disk;
const service = @import("ahci").service.inbox;

const Status = @import("shared").invocation.types.protocol.Status;

pub fn main() noreturn {
    const launch = data.current() orelse service.stop(@intFromEnum(Status.InvalidArgument));
    if (launch.LauncherID == 0) service.stop(@intFromEnum(Status.InvalidArgument));
    const volume = disk.verify() catch service.stop(@intFromEnum(Status.InvalidState));
    service.listen(volume, launch.LauncherID);
}
