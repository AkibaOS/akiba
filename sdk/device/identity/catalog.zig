//! Encode Reported Device Facts And Resolve Provider Protocol Names

const std = @import("std");

const block = @import("sdk").storage.constants.postman;
const display = @import("sdk").display.constants.postman;
const hardware = @import("sdk").device.identity.hardware;
const keyboard = @import("sdk").keyboard.constants.postman;
const names = @import("sdk").device.constants.contract;
const types = @import("sdk").device.types.contract;

pub fn protocol(interface: types.Interface) types.Protocol {
    return switch (interface) {
        .Keyboard => .{ .Name = names.KEYBOARD, .Version = keyboard.VERSION },
        .Display => .{ .Name = names.DISPLAY, .Version = display.VERSION },
        .Block => .{ .Name = names.BLOCK, .Version = block.VERSION },
    };
}

pub fn parseInterface(text: []const u8) ?types.Interface {
    for (std.meta.tags(types.Interface)) |tag| {
        if (std.mem.eql(u8, text, protocol(tag).Name)) return tag;
    }
    return null;
}

pub fn compatible(text: []const u8) ?types.EncodedID {
    if (text.len == 0 or text.len >= names.ID_BYTES or text[0] < 'a' or text[0] > 'z') return null;
    var separator = false;
    var segment = false;
    for (text) |byte| switch (byte) {
        'a'...'z', '0'...'9' => segment = true,
        '.' => {
            if (!segment) return null;
            separator = true;
            segment = false;
        },
        else => return null,
    };
    if (!separator or !segment) return null;
    var result: types.EncodedID = @splat(0);
    @memcpy(result[0..text.len], text);
    return result;
}

pub fn pciClass(class: u24) types.EncodedID {
    var result: types.EncodedID = @splat(0);
    _ = std.fmt.bufPrint(&result, names.PCI_CLASS_FORMAT, .{class}) catch unreachable;
    return result;
}

pub fn encodeIdentity(identity: types.Identity) types.EncodedIdentity {
    return .{
        .Interface = @intFromEnum(identity.Interface),
        .Compatible = identity.Compatible,
        .Hardware = if (identity.Hardware) |id| hardware.encode(id) else @splat(0),
    };
}

pub fn decodeIdentity(bytes: *const types.EncodedIdentity) ?types.Identity {
    const interface = std.enums.fromInt(types.Interface, bytes.Interface) orelse return null;
    const id = compatible(unpad(&bytes.Compatible) orelse return null) orelse return null;
    const exact = unpad(&bytes.Hardware) orelse return null;
    return .{ .Interface = interface, .Compatible = id, .Hardware = if (exact.len == 0) null else hardware.parse(exact) orelse return null };
}

fn unpad(bytes: *const types.EncodedID) ?[]const u8 {
    const length = std.mem.indexOfScalar(u8, bytes, 0) orelse return null;
    if (!std.mem.allEqual(u8, bytes[length..], 0)) return null;
    return bytes[0..length];
}
