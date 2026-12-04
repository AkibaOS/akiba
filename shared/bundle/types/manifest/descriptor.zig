//! Owned Binary Type And Device Match Claims

const limits = @import("shared").bundle.constants.contract;

const Offer = @import("sdk").device.types.offer.Offer;
const Selector = @import("sdk").device.types.selector.Selector;

pub const BinaryType = @import("shared").bundle.types.manifest.recipe.BinaryType;
pub const Interface = @import("sdk").device.types.contract.Interface;

pub const Descriptor = struct {
    Type: BinaryType,
    Provider: ?Offer = null,
    Selectors: [limits.MAX_MATCHES]Selector = undefined,
    SelectorCount: usize = 0,
};
