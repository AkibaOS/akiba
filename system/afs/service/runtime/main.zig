//! Mount The Assigned Volume And Serve The Initial AFS Requests

const afs = @import("shared").afs;
const data = @import("sdk").entry.record.data;
const inbox = @import("afs").service.inbox;
const mount = @import("afs").volume.mount;

const Status = @import("shared").invocation.types.protocol.Status;

var scratch: [afs.constants.sizes.MAXIMUM_CELL_SIZE]u8 = undefined;

pub fn main() noreturn {
    const launch = data.current() orelse inbox.stop(@intFromEnum(Status.InvalidArgument));
    var settings = mount.parameters(launch) catch inbox.stop(@intFromEnum(Status.InvalidState));
    var sectors = mount.open(&settings, &scratch) catch inbox.stop(@intFromEnum(Status.InvalidState));
    const catalog = afs.read.catalog.mountHeader(afs.read.sectors.reader(&sectors), sectors.Header, &scratch) catch inbox.stop(@intFromEnum(Status.InvalidState));
    inbox.listen(&catalog, settings, launch.LauncherID, &scratch);
}
