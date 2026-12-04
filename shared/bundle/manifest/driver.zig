//! Validate The Driver Declaration Against Its World Target

const elf = @import("shared").elf;
const platform = @import("sdk").device.identity.platform;

const Descriptor = @import("shared").bundle.types.manifest.descriptor.Descriptor;
const Offer = @import("sdk").device.types.offer.Offer;

pub fn declaration(description: Descriptor, bytes: []const u8) ?Offer {
    if (description.Type != .Driver) return null;
    const offer = elf.read.driver.offer(bytes) orelse return null;
    for (description.Selectors[0..description.SelectorCount]) |*key| {
        const required = platform.knownInterface(key) orelse continue;
        if (offer.Interface != @intFromEnum(required)) return null;
    }
    return offer;
}
