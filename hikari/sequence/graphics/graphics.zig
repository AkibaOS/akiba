//! Hikari Graphics Output Locator

const boot = @import("shared").boot;
const efi = @import("hikari").efi;
const pixel = @import("sdk").display.geometry.pixel;

const FramebufferInfo = boot.types.framebuffer.FramebufferInfo;
const Mode = efi.types.graphics.GraphicsOutputProtocolMode;

pub fn getGraphicsOutput(boot_services: *efi.types.services.boot.BootServices) ?*efi.types.protocols.graphics.GraphicsOutputProtocol {
    var graphics_output: ?*anyopaque = null;
    const status = boot_services.LocateProtocol(
        &efi.constants.guids.GRAPHICS_OUTPUT_PROTOCOL,
        null,
        &graphics_output,
    );
    if (efi.status.isError(status)) {
        return null;
    }
    return @ptrCast(@alignCast(graphics_output));
}

pub fn framebuffer(mode: *const Mode) ?FramebufferInfo {
    if (mode.Mode >= mode.MaxMode or mode.SizeOfInfo < @sizeOf(efi.types.graphics.GraphicsOutputModeInformation)) return null;
    const info = mode.Info;
    const format: boot.types.framebuffer.PixelFormat = switch (info.PixelFormat) {
        .RGB => .RGB,
        .BGR => .BGR,
        else => return null,
    };
    const shifts = pixel.shifts(format);
    const result: FramebufferInfo = .{
        .Base = mode.FramebufferBase,
        .Size = mode.FramebufferSize,
        .Width = info.HorizontalResolution,
        .Height = info.VerticalResolution,
        .Stride = info.PixelsPerScanLine,
        .PixelFormat = format,
        .RedMaskSize = @bitSizeOf(u8),
        .RedMaskShift = shifts.Red,
        .GreenMaskSize = @bitSizeOf(u8),
        .GreenMaskShift = shifts.Green,
        .BlueMaskSize = @bitSizeOf(u8),
        .BlueMaskShift = shifts.Blue,
        .Reserved = .{ 0, 0 },
    };
    return if (result.isValid()) result else null;
}
