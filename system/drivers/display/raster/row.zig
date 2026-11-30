//! Convert A Complete RGB Row To The Actual Display Format

const color = @import("sdk").display.geometry.pixel;
const format = @import("sdk").display.constants.format;

const PixelFormat = @import("sdk").display.types.pixel.PixelFormat;

pub fn pack(mode: PixelFormat, rgb: []const u8, output: []u32) bool {
    if ((mode != .RGB and mode != .BGR) or rgb.len % format.RGB_BYTES != 0 or output.len != rgb.len / format.RGB_BYTES)
        return false;
    for (output, 0..) |*pixel, index| {
        const bytes = rgb[index * format.RGB_BYTES ..][0..format.RGB_BYTES];
        pixel.* = color.encode(mode, bytes[0], bytes[1], bytes[2]);
    }
    return true;
}
