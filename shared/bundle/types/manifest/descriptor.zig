//! Owned Binary Type And Device Match Claims

const limits = @import("shared").bundle.constants.contract;

const EncodedID = @import("sdk").device.types.contract.EncodedID;
const HardwareID = @import("sdk").device.types.contract.HardwareID;
const Offer = @import("sdk").device.types.offer.Offer;
const Platform = @import("sdk").device.types.contract.Platform;

pub const BinaryType = @import("shared").bundle.types.manifest.recipe.BinaryType;
pub const Interface = @import("sdk").device.types.contract.Interface;
pub const Priority = enum { Compatible, Hardware };

pub const Descriptor = struct {
    Type: BinaryType,
    Provider: ?Offer = null,
    Platform: ?Platform = null,
    Compatible: [limits.MAX_MATCHES]EncodedID = undefined,
    CompatibleCount: usize = 0,
    Hardware: [limits.MAX_MATCHES]HardwareID = undefined,
    HardwareCount: usize = 0,
};
