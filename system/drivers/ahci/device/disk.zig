//! Verify And Serve The Assigned AHCI Disk In Persona Mode

const std = @import("std");

const gpt = @import("sdk").gpt.read;
const identify = @import("sdk").storage.ata.identify;
const invoke = @import("sdk").invocation.call.native;
const wire = @import("sdk").storage.constants.postman;

const DiskError = @import("../errors/device/disk.zig").DiskError;
const Operation = @import("sdk").device.types.operation.Operation;
const Read = @import("sdk").storage.types.block.Read;
const Source = @import("sdk").storage.types.sector.Source;
const Status = @import("sdk").invocation.types.protocol.Status;
const Volume = @import("sdk").storage.types.volume.Volume;

var handle: u64 = 0;

pub fn verify() !Volume {
    const lease = invoke.call(.Device, @intFromEnum(Operation.Lease), 0, 0, 0);
    if (lease.Status != @intFromEnum(Status.Success) or lease.Value == 0) return DiskError.DeviceRefused;
    handle = lease.Value;
    var volume: Volume = undefined;
    try call(.BlockDescribe, @intFromPtr(&volume));
    var scratch: [wire.SECTOR_BYTES]u8 = undefined;
    try call(.BlockIdentify, @intFromPtr(&scratch));
    const sectors = try identify.capacity(&scratch);
    const source: Source = .{ .Context = &volume, .Read = read, .BlockBytes = wire.SECTOR_BYTES, .LastLBA = sectors - 1 };
    if (volume.isValid()) {
        if (!try gpt.identity.matchSectors(volume, source, &scratch)) return DiskError.VolumeMismatch;
    } else {
        if (!std.meta.eql(volume, std.mem.zeroes(Volume))) return DiskError.VolumeMismatch;
        volume = (try gpt.select.native(source, &scratch)) orelse return DiskError.VolumeMismatch;
    }
    try call(.BlockConfirm, @intFromPtr(&volume));
    return volume;
}

pub fn available() bool {
    const lease = invoke.call(.Device, @intFromEnum(Operation.Lease), 0, 0, 0);
    return handle != 0 and lease.Status == @intFromEnum(Status.Success) and lease.Value == handle;
}

pub fn allowsReader(peer: u64) bool {
    const result = invoke.call(.Device, @intFromEnum(Operation.BlockAllowsReader), handle, peer, 0);
    return result.Status == @intFromEnum(Status.Success);
}

pub fn readSector(lba: u64, block: []u8) DiskError!void {
    if (block.len != wire.SECTOR_BYTES) return DiskError.InvalidSectorBuffer;
    const request: Read = .{ .Sector = lba, .Destination = @intFromPtr(block.ptr) };
    try call(.BlockRead, @intFromPtr(&request));
}

fn read(_: *anyopaque, lba: u64, block: []u8) !void {
    try readSector(lba, block);
}

fn call(operation: Operation, argument: u64) DiskError!void {
    const result = invoke.call(.Device, @intFromEnum(operation), handle, argument, 0);
    if (result.Status != @intFromEnum(Status.Success)) return DiskError.DeviceRefused;
}
