//! Open The Assigned AHCI Device And Serve Requests

const disk = @import("ahci").device.disk;
const service = @import("ahci").service.inbox;

const Status = @import("shared").persona.types.invocation.Status;

pub fn main() noreturn {
    const device = disk.verify() catch service.stop(@intFromEnum(Status.InvalidState));
    service.listen(device);
}
