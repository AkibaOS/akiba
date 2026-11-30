//! Mount The Assigned Volume Through A Block Provider

const std = @import("std");

const afs = @import("shared").afs;
const block = @import("sdk").storage.client.block;
const install = @import("shared").location.strings.installed.paths;
const wire = @import("sdk").storage.constants.postman;

const Mount = afs.types.service.mount.Mount;
const SectorVolume = afs.types.read.sectors.SectorVolume;
const View = @import("sdk").entry.types.record.view.View;

pub fn parameters(launch: View) !Mount {
    if (launch.LauncherID == 0 or launch.Parameters.len != @sizeOf(Mount) or
        !std.mem.eql(u8, launch.Identity, install.AFS_IDENTITY)) return error.InvalidMount;
    const result = std.mem.bytesToValue(Mount, launch.Parameters[0..@sizeOf(Mount)]);
    if (result.WeaverID == 0 or result.BlockProviderID == 0 or result.LastSector == 0) return error.InvalidMount;
    return result;
}

pub fn open(settings: *Mount, scratch: []u8) !SectorVolume {
    return afs.read.sectors.open(.{
        .Context = settings,
        .Read = sector,
        .BlockBytes = wire.SECTOR_BYTES,
        .LastLBA = settings.LastSector,
    }, 0, settings.LastSector, scratch);
}

fn sector(context: *anyopaque, index: u64, output: []u8) !void {
    const settings: *const Mount = @ptrCast(@alignCast(context));
    if (index > settings.LastSector) return error.InvalidSector;
    try block.read(settings.BlockProviderID, index, output);
}
