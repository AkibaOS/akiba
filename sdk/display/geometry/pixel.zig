//! Encode Display Pixels And Describe Their Channel Positions

const PixelFormat = @import("sdk").display.types.pixel.PixelFormat;
const Shifts = @import("sdk").display.types.channels.Shifts;

pub fn shifts(format: PixelFormat) Shifts {
    return if (format == .RGB)
        .{ .Red = 0, .Green = @bitSizeOf(u8), .Blue = 2 * @bitSizeOf(u8) }
    else
        .{ .Red = 2 * @bitSizeOf(u8), .Green = @bitSizeOf(u8), .Blue = 0 };
}

pub fn encode(format: PixelFormat, red: u8, green: u8, blue: u8) u32 {
    const layout = shifts(format);
    return (@as(u32, red) << layout.Red) | (@as(u32, green) << layout.Green) | (@as(u32, blue) << layout.Blue);
}
