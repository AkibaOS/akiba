//! Interpret Bundle Roles And Public Provider Names

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const schema = @import("shared").bundle.strings.schema;

const BinaryType = @import("shared").bundle.types.manifest.descriptor.BinaryType;
const Interface = @import("sdk").device.types.contract.Interface;

pub fn bundleType(text: []const u8) ?BinaryType {
    if (std.mem.eql(u8, text, schema.CLI)) return .Cli;
    if (std.mem.eql(u8, text, schema.GUI)) return .Gui;
    if (std.mem.eql(u8, text, schema.SERVICE)) return .Service;
    if (std.mem.eql(u8, text, schema.DRIVER)) return .Driver;
    return null;
}

pub fn interface(text: []const u8) ?Interface {
    return catalog.parseInterface(text);
}
