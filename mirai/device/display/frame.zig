//! Copy Validated Driver Rows To The Adopted Boot Framebuffer

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const copy = @import("mirai").user.copy.transfer;
const geometry = @import("sdk").display.geometry.rectangle;
const guard = @import("asm").interrupts.guard;
const identity = @import("mirai").device.strings.instance.identity;
const instances = @import("mirai").device.instance.registry;
const limits = @import("mirai").user.constants.limits;
const locations = @import("mirai").device.constants.instance.limits;
const messages = @import("mirai").device.strings.instance.messages;
const postman = @import("mirai").postman;

const Framebuffer = @import("shared").boot.types.framebuffer.FramebufferInfo;
const Mode = @import("sdk").display.types.mode.Mode;
const Row = @import("sdk").display.types.row.Row;
const Thread = @import("mirai").thread.types.thread.Thread;

var framebuffer: ?Framebuffer = null;
var surface: ?u64 = null;

pub fn adopt(descriptor: Framebuffer) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (framebuffer != null or !descriptor.isValid()) return;
    surface = instances.register(.Framebuffer, locations.FIRMWARE_SURFACE, .{
        .Interface = .Display,
        .Compatible = comptime catalog.compatible(identity.FIRMWARE_SURFACE).?,
    }) orelse @panic(messages.REGISTRY_FULL);
    framebuffer = descriptor;
}

pub fn check(caller: *Thread, handle: u64) !void {
    try postman.validate.current(caller);
    const target = instances.resolve(caller.Owner, handle) orelse return error.InvalidCaller;
    if (target.Kind != .Framebuffer or target.ID != surface) return error.InvalidTarget;
}

pub fn mode(caller: *Thread, handle: u64) !Mode {
    try check(caller, handle);
    const current = framebuffer orelse return error.NotInitialized;
    return describe(current);
}

pub fn present(caller: *Thread, handle: u64, row: Row) !void {
    const flags = guard.acquire();
    defer guard.release(flags);
    try check(caller, handle);
    const current = framebuffer orelse return error.NotInitialized;
    if (row.Reserved != 0 or row.Width > limits.MAX_COPY_BYTES / @sizeOf(u32)) return error.InvalidArgument;
    const offset = geometry.rowOffset(describe(current), row.X, row.Y, row.Width, @intCast(current.Size / @sizeOf(u32))) orelse return error.InvalidArgument;
    var bytes: [limits.MAX_COPY_BYTES]u8 = undefined;
    const length = @as(usize, row.Width) * @sizeOf(u32);
    try copy.read(caller.Owner, bytes[0..length], row.Pixels);
    const destination: [*]volatile u32 = @ptrFromInt(current.Base);
    for (0..row.Width) |index| destination[offset + index] = std.mem.readInt(u32, bytes[index * @sizeOf(u32) ..][0..@sizeOf(u32)], .little);
}

fn describe(current: Framebuffer) Mode {
    return .{ .Width = current.Width, .Height = current.Height, .Stride = current.Stride, .Format = current.PixelFormat };
}
