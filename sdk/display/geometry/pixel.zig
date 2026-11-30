//! Encode A Packed Display Pixel In Native Byte Order

const std = @import("std");

const PixelFormat = @import("sdk").display.types.pixel.PixelFormat;

pub fn encode(format: PixelFormat, red: u8, green: u8, blue: u8) u32 {
    const bytes: [@sizeOf(u32)]u8 = if (format == .RGB) .{ red, green, blue, 0 } else .{ blue, green, red, 0 };
    return std.mem.readInt(u32, &bytes, .little);
}
