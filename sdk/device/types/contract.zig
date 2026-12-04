//! Public Device Identities And Provider Protocol Types

const constants = @import("sdk").device.constants.contract;

pub const Interface = enum(u64) { Keyboard = 0, Display = 1, Block = 2 };
pub const EncodedID = [constants.ID_BYTES]u8;

pub const HardwareID = struct {
    Vendor: u16,
    Device: u16,
};

pub const Platform = union(enum) {
    I8042Keyboard: u8,
    UefiGopLinear: void,
};

pub const PlatformKind = enum(u64) { None, I8042Keyboard, UefiGopLinear };

pub const Identity = struct {
    Interface: Interface,
    Compatible: EncodedID = @splat(0),
    Hardware: ?HardwareID = null,
    Platform: ?Platform = null,
};

pub const EncodedIdentity = extern struct {
    Interface: u64,
    Compatible: EncodedID,
    Hardware: EncodedID,
    Platform: u64 = @intFromEnum(PlatformKind.None),
    Detail: u64 = 0,
};

pub const Protocol = struct {
    Name: []const u8,
    Version: u64,
};
