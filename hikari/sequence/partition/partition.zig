//! Locate The AFS Partition On The Firmware Boot Disk

const std = @import("std");

const efi = @import("hikari").efi;
const location = @import("hikari").disk.device.location;
const path = @import("shared").boot.device.path;
const probe = @import("hikari").disk.table.probe;

const Discovery = @import("hikari").sequence.types.partition.discovery.Discovery;
const DiscoveryError = @import("hikari").sequence.errors.partition.discovery.DiscoveryError;
const PartitionInfo = @import("hikari").sequence.types.partition.discovery.PartitionInfo;
const ProbeError = @import("hikari").disk.errors.probe.ProbeError;
const status = efi.constants.status.codes;

pub fn findAfsPartition(state: *Discovery, loaded: ?[]const u8) DiscoveryError!?PartitionInfo {
    if (!state.Handles.isEmpty() or !state.Scratch.Pool.isEmpty()) return error.ReleaseFailed;
    const services = state.BootServices;
    var handle_count: usize = 0;
    var handles: ?[*]efi.types.base.Handle = null;
    if (services.LocateHandleBuffer(.ByProtocol, &efi.constants.guids.BLOCK_IO_PROTOCOL, null, &handle_count, @ptrCast(&handles)) != status.SUCCESS) return null;
    const bytes = std.math.mul(usize, handle_count, @sizeOf(efi.types.base.Handle)) catch {
        state.Handles.Untrusted = true;
        return error.InvalidFirmwareReply;
    };
    const raw: ?[*]align(8) u8 = if (handles) |list| @ptrCast(list) else null;
    if (!efi.buffer.recordPool(&state.Handles, raw, bytes)) return error.InvalidFirmwareReply;
    const chosen = scan(state, handles.?[0..handle_count], loaded);
    if (!state.Scratch.Pool.isEmpty() or !efi.buffer.releasePool(services, &state.Handles)) return error.ReleaseFailed;
    return chosen;
}

pub fn deinitialize(state: *Discovery) bool {
    const scratch = efi.buffer.release(state.BootServices, &state.Scratch);
    const handles = efi.buffer.releasePool(state.BootServices, &state.Handles);
    return scratch and handles;
}

fn scan(state: *Discovery, handles: []const efi.types.base.Handle, loaded: ?[]const u8) DiscoveryError!?PartitionInfo {
    const services = state.BootServices;
    var found: ?PartitionInfo = null;
    var rejected: ?ProbeError = null;
    for (handles) |handle| {
        var interface: ?*anyopaque = null;
        if (efi.status.isError(services.HandleProtocol(handle, &efi.constants.guids.BLOCK_IO_PROTOCOL, &interface))) continue;
        const protocol: *efi.types.protocols.block.BlockIoProtocol = @ptrCast(@alignCast(interface orelse continue));
        if (protocol.Media.LogicalPartition) continue;
        const whole = location.device(services, handle);
        if (loaded) |source| {
            if (whole == null or !path.ownsPartition(whole.?, source)) continue;
        }
        const candidate = probe.read(services, &state.Scratch, protocol) catch |failure| {
            if (loaded != null or failure == error.ReleaseFailed or failure == error.AllocationFailed or
                failure == error.MediaChanged or failure == error.AmbiguousPartition) return failure;
            if (rejected == null) rejected = failure;
            continue;
        } orelse continue;
        if (found != null) return error.AmbiguousDisk;
        found = .{ .Media = candidate.Media, .Volume = candidate.Volume, .Transport = if (whole) |bytes| path.decode(bytes) else .Unknown };
    }
    if (found) |selected| {
        if (!selected.Media.isCurrent()) return error.MediaChanged;
        return selected;
    }
    if (rejected) |failure| return failure;
    return null;
}
