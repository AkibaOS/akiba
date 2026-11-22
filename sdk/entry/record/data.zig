//! Inspect Optional Launch Data Without Changing The Main Signature

const std = @import("std");

const layout = @import("sdk").entry.constants.record.layout;
const local = @import("sdk").entry.record.local;
const wire = @import("sdk").entry.record.wire;

const View = @import("sdk").entry.types.record.view.View;

pub fn current() ?View {
    const address = local.location();
    if (address == 0 or address > std.math.maxInt(usize) - layout.HEADER_BYTES) return null;
    const bytes: [*]const u8 = @ptrFromInt(address);
    const header = wire.decode(bytes[0..layout.HEADER_BYTES], std.math.maxInt(usize) - address) catch return null;
    const split: usize = @intCast(layout.HEADER_BYTES + header.IdentityLength);
    return .{
        .Identity = bytes[layout.HEADER_BYTES..split],
        .Parameters = bytes[split..@intCast(header.ByteLength)],
        .LauncherID = header.LauncherID,
    };
}
