//! Public Device Compatibility And Provider Protocol Types

const constants = @import("sdk").device.constants.contract;

pub const DeviceID = enum { Ps2Keyboard, PciAhci, FirmwareFramebuffer };
pub const Interface = enum { Keyboard, Display, Block };
pub const EncodedID = [constants.ID_BYTES]u8;

pub const Device = struct {
    ID: []const u8,
    Interface: Interface,
};

pub const Protocol = struct {
    Name: []const u8,
    Version: u64,
};
