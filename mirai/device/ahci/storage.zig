//! Bind AHCI I/O State To Checked Device Assignments

const std = @import("std");

const attachment = @import("mirai").device.ahci.attachment;
const codec = @import("shared").ahci.discover.location;
const guard = @import("asm").interrupts.guard;
const identify = @import("sdk").storage.ata.identify;
const instances = @import("mirai").device.instance.registry;
const limits = @import("mirai").device.constants.instance.limits;
const postman = @import("mirai").postman;
const selected = @import("mirai").device.ahci.selected;
const wire = @import("shared").ahci.constants.command.dma;

const Address = @import("shared").ahci.types.discover.configuration.Address;
const Disk = @import("mirai").device.types.ahci.disk.Disk;
const Identity = @import("sdk").device.types.contract.Identity;
const Location = @import("shared").ahci.types.discover.selection.Location;
const Operation = @import("shared").ahci.types.command.operation.Operation;
const Thread = @import("mirai").thread.types.thread.Thread;
const Volume = @import("shared").boot.types.volume.Volume;

var records: [limits.MAX_INSTANCES]?Disk = @splat(null);

pub fn controller(address: Address, identity: Identity) error{CapacityReached}!u64 {
    return instances.branch(.PciFunction, @as(u16, @bitCast(address)), identity) orelse error.CapacityReached;
}

pub fn register(location: Location, identity: Identity) error{CapacityReached}!u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const key = codec.encode(location);
    const parent = try controller(location.Address, identity);
    const identifier = instances.child(.Ahci, key, identity, parent) orelse return error.CapacityReached;
    const index = instances.slotOf(identifier) orelse unreachable;
    const slot = &records[index];
    if (slot.* == null or slot.*.?.ID != identifier) slot.* = .{ .ID = identifier, .Location = location };
    return identifier;
}

pub fn authorize(caller: *Thread, handle: u64) !*Disk {
    try postman.validate.current(caller);
    const device = instances.resolve(caller.Owner, handle) orelse return error.InvalidCaller;
    if (device.Kind != .Ahci) return error.InvalidTarget;
    const index = instances.slotOf(device.ID) orelse return error.InvalidTarget;
    const record = if (records[index]) |*value| value else return error.InvalidTarget;
    if (record.ID != device.ID) return error.InvalidTarget;
    if (record.Handle != handle) record.* = .{ .ID = record.ID, .Location = record.Location, .Handle = handle };
    return record;
}

pub fn transfer(record: *Disk, operation: Operation, output: []u8) !void {
    switch (operation) {
        .Identify => if (record.Volume != null) return error.InvalidState,
        .Read => |sector| {
            const last = record.LastSector orelse return error.InvalidState;
            if (sector > last) return error.InvalidArgument;
            if (record.Volume) |volume| {
                if (sector < volume.FirstLBA or sector > volume.LastLBA) return error.InvalidArgument;
            }
        },
    }
    try selected.execute(record.Location, operation, output);
    if (operation == .Identify) record.LastSector = (try identify.capacity(output[0..wire.SECTOR_BYTES])) - 1;
}

pub fn confirmDisk(record: *Disk, volume: Volume) !void {
    if (record.Volume != null or !volume.isValid() or volume.BlockBytes != wire.SECTOR_BYTES or
        volume.DiskLastLBA != record.LastSector) return error.InvalidState;
    try attachment.verifyDetached(record.Location);
    record.Volume = volume;
}

pub fn verified(identifier: u64, handle: u64, expected: Volume) bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (handle == 0) return false;
    const index = instances.slotOf(identifier) orelse return false;
    const record = records[index] orelse return false;
    if (record.ID != identifier) return false;
    const volume = record.Volume orelse return false;
    return record.Handle == handle and std.meta.eql(volume, expected);
}
