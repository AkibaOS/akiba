//! Describe Package Fields Using The SDK Device Contract

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const labels = @import("mkbinary").strings.command;
const record = @import("sdk").entry.constants.record.layout;

const DeviceID = @import("sdk").device.types.contract.DeviceID;

pub fn manifest() void {
    std.debug.print(labels.MANIFEST, .{record.VERSION});
    for (std.meta.tags(DeviceID)) |id| {
        const device = catalog.device(id);
        const protocol = catalog.protocol(device.Interface);
        std.debug.print(labels.DEVICE_CONTRACT, .{ device.ID, protocol.Name, protocol.Version });
    }
}
