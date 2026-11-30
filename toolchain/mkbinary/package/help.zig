//! Describe Package Fields And Supported Provider Protocols

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const labels = @import("mkbinary").strings.command;
const record = @import("sdk").entry.constants.record.layout;

const Interface = @import("sdk").device.types.contract.Interface;

pub fn manifest() void {
    std.debug.print(labels.MANIFEST, .{record.VERSION});
    for (std.meta.tags(Interface)) |interface| {
        const protocol = catalog.protocol(interface);
        std.debug.print(labels.PROVIDER_CONTRACT, .{ protocol.Name, protocol.Version });
    }
}
