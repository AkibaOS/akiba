//! Start And Verify The Initial AHCI Block Provider

const std = @import("std");

const block = @import("sdk").storage.client.block;
const defaults = @import("pulse").world.constants.defaults;
const driver = @import("pulse").supervision.client.driver;
const invoke = @import("shared").invocation.call.native;
const magic = @import("sdk").afs.constants.magic;
const service = @import("pulse").supervision.client.service;
const wire = @import("sdk").storage.constants.postman;

const BootDisk = @import("pulse").supervision.types.runtime.boot.BootDisk;
const Operation = @import("shared").pulse.types.boot.storage.Operation;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start() !BootDisk {
    const launched = invoke.call(.BootstrapStorage, @intFromEnum(Operation.StartAhci), 0, 0, 0);
    if (launched.Status != @intFromEnum(Status.Success) or launched.Value == 0) return error.AhciStartRefused;
    if (!driver.offered(launched.Value, .Block, defaults.TIMEOUT_TICKS) or !firstSector(launched.Value))
        return service.rollback(error.AhciHandshakeRefused, &.{launched.Value});
    const confirmed = invoke.call(.BootstrapStorage, @intFromEnum(Operation.ConfirmAhci), launched.Value, 0, 0);
    if (confirmed.Status != @intFromEnum(Status.Success) or confirmed.Value == 0)
        return service.rollback(error.AhciHandshakeRefused, &.{launched.Value});
    return .{ .KataID = launched.Value, .InstanceID = confirmed.Value };
}

fn firstSector(identifier: u64) bool {
    var bytes: [wire.SECTOR_BYTES]u8 = undefined;
    block.readWith(identifier, 0, &bytes, defaults.TIMEOUT_TICKS, service.timedCall) catch return false;
    return std.mem.readInt(u64, bytes[0..@sizeOf(u64)], .little) == magic.SIGNATURE;
}
