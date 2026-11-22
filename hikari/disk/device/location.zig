//! Acquire Checked Firmware Device And Loaded Image Provenance

const std = @import("std");

const efi = @import("hikari").efi;
const fields = @import("shared").boot.constants.device.path;
const limits = @import("hikari").disk.constants.location;
const path = @import("shared").boot.device.path;

const BootServices = efi.types.services.boot.BootServices;
const Handle = efi.types.base.Handle;
const Loaded = efi.types.protocols.image.LoadedImageProtocol;

pub fn image(services: *BootServices, handle: Handle) ?*const Loaded {
    var interface: ?*anyopaque = null;
    if (services.HandleProtocol(handle, &efi.constants.guids.LOADED_IMAGE_PROTOCOL, &interface) != efi.constants.status.codes.SUCCESS) return null;
    const pointer = interface orelse return null;
    if (@intFromPtr(pointer) % @alignOf(Loaded) != 0) return null;
    return @ptrCast(@alignCast(pointer));
}

pub fn device(services: *BootServices, handle: Handle) ?[]const u8 {
    var interface: ?*anyopaque = null;
    if (services.HandleProtocol(handle, &efi.constants.guids.DEVICE_LOCATION_PROTOCOL, &interface) != efi.constants.status.codes.SUCCESS) return null;
    const raw: [*]const u8 = @ptrCast(interface orelse return null);
    if (@intFromPtr(raw) > std.math.maxInt(usize) - fields.LIMIT) return null;
    return path.complete(raw[0..fields.LIMIT]);
}

pub fn forImage(services: *BootServices, loaded: *const Loaded) ?[]const u8 {
    var current = loaded;
    for (0..limits.MAX_IMAGE_ANCESTORS) |_| {
        if (current.DeviceHandle) |handle| {
            if (device(services, handle)) |value| return value;
        }
        current = image(services, current.ParentHandle orelse return null) orelse return null;
    }
    return null;
}
