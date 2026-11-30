//! Encode And Parse A Measured PCI Vendor And Device Identity

const std = @import("std");

const names = @import("sdk").device.constants.contract;

const EncodedID = @import("sdk").device.types.contract.EncodedID;
const HardwareID = @import("sdk").device.types.contract.HardwareID;

pub fn encode(id: HardwareID) EncodedID {
    var output: EncodedID = @splat(0);
    _ = std.fmt.bufPrint(&output, names.PCI_HARDWARE_FORMAT, .{ id.Vendor, id.Device }) catch unreachable;
    return output;
}

pub fn parse(text: []const u8) ?HardwareID {
    const vendor_start = names.PCI_HARDWARE_PREFIX.len;
    const separator = vendor_start + names.PCI_HARDWARE_DIGITS;
    const device_start = separator + 1;
    if (text.len != device_start + names.PCI_HARDWARE_DIGITS or !std.mem.startsWith(u8, text, names.PCI_HARDWARE_PREFIX) or
        text[separator] != names.PCI_HARDWARE_SEPARATOR) return null;
    const vendor = word(text[vendor_start..separator]) orelse return null;
    if (vendor == 0 or vendor == std.math.maxInt(u16)) return null;
    return .{ .Vendor = vendor, .Device = word(text[device_start..]) orelse return null };
}

fn word(text: []const u8) ?u16 {
    for (text) |digit| switch (digit) {
        '0'...'9', 'a'...'f' => {},
        else => return null,
    };
    return std.fmt.parseInt(u16, text, 16) catch null;
}
