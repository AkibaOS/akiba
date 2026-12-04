//! Validate The Driver Declaration Against Its World Target

const elf = @import("shared").elf;

const Descriptor = @import("shared").bundle.types.manifest.descriptor.Descriptor;
const Interface = @import("sdk").device.types.contract.Interface;
const Offer = @import("sdk").device.types.offer.Offer;

pub fn declaration(description: Descriptor, bytes: []const u8) ?Offer {
    if (description.Type != .Driver) return null;
    const offer = elf.read.driver.offer(bytes) orelse return null;
    if (description.Platform) |target| {
        const required: Interface = switch (target) {
            .I8042Keyboard => .Keyboard,
            .UefiGopLinear => .Display,
        };
        if (offer.Interface != @intFromEnum(required)) return null;
    }
    return offer;
}
