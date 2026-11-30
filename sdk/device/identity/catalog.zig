//! Resolve Public Device And Interface Names By Their Explicit Contracts

const std = @import("std");

const block = @import("sdk").storage.constants.postman;
const display = @import("sdk").display.constants.postman;
const keyboard = @import("sdk").keyboard.constants.postman;
const names = @import("sdk").device.constants.contract;
const types = @import("sdk").device.types.contract;

pub fn device(id: types.DeviceID) types.Device {
    return switch (id) {
        .Ps2Keyboard => .{ .ID = names.PS2_KEYBOARD, .Interface = .Keyboard },
        .PciAhci => .{ .ID = names.PCI_AHCI, .Interface = .Block },
        .FirmwareFramebuffer => .{ .ID = names.FIRMWARE_FRAMEBUFFER, .Interface = .Display },
    };
}

pub fn protocol(interface: types.Interface) types.Protocol {
    return switch (interface) {
        .Keyboard => .{ .Name = names.KEYBOARD, .Version = keyboard.VERSION },
        .Display => .{ .Name = names.DISPLAY, .Version = display.VERSION },
        .Block => .{ .Name = names.BLOCK, .Version = block.VERSION },
    };
}

pub fn parseDevice(text: []const u8) ?types.DeviceID {
    for (std.meta.tags(types.DeviceID)) |tag| {
        if (std.mem.eql(u8, text, device(tag).ID)) return tag;
    }
    return null;
}

pub fn parseInterface(text: []const u8) ?types.Interface {
    for (std.meta.tags(types.Interface)) |tag| {
        if (std.mem.eql(u8, text, protocol(tag).Name)) return tag;
    }
    return null;
}

pub fn encode(id: types.DeviceID) types.EncodedID {
    const text = device(id).ID;
    var result: types.EncodedID = @splat(0);
    @memcpy(result[0..text.len], text);
    return result;
}

pub fn decode(bytes: *const types.EncodedID) ?types.DeviceID {
    const length = std.mem.indexOfScalar(u8, bytes, 0) orelse return null;
    if (!std.mem.allEqual(u8, bytes[length..], 0)) return null;
    return parseDevice(bytes[0..length]);
}
