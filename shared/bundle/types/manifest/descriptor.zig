//! Owned Binary Type And Compatibility Facts

const std = @import("std");

const DeviceID = @import("sdk").device.types.contract.DeviceID;

pub const BinaryType = @import("shared").bundle.types.manifest.recipe.BinaryType;
pub const Interface = @import("sdk").device.types.contract.Interface;

pub const Descriptor = struct {
    Type: BinaryType,
    Provides: std.EnumArray(Interface, ?u64) = .initFill(null),
    Matches: std.EnumSet(DeviceID) = .initEmpty(),
};
