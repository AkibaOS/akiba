//! Feed A Checked EFI Block Into The Shared GPT Reader

const efi = @import("hikari").efi;
const limits = @import("shared").afs.constants.sizes;
const select = @import("shared").gpt.read.select;

const AlignedBuffer = efi.types.buffer.claims.AlignedBuffer;
const BlockIoProtocol = efi.types.protocols.block.BlockIoProtocol;
const BootServices = efi.types.services.boot.BootServices;
const Located = @import("hikari").disk.types.table.volume.Located;
const MediaSnapshot = @import("hikari").disk.types.media.MediaSnapshot;
const ProbeError = @import("hikari").disk.errors.probe.ProbeError;

pub fn read(services: *BootServices, scratch: *AlignedBuffer, protocol: *BlockIoProtocol) ProbeError!?Located {
    if (!scratch.Pool.isEmpty()) return error.ReleaseFailed;
    var media = MediaSnapshot.capture(protocol) orelse return null;
    if (media.LogicalPartition) return null;
    if (media.BlockSize == 0 or media.BlockSize > limits.MAXIMUM_CELL_SIZE) return error.InvalidSource;
    if (!efi.buffer.allocate(services, media.BlockSize, media.IOAlign, scratch))
        return if (scratch.Pool.isEmpty()) error.AllocationFailed else error.ReleaseFailed;
    const volume = select.firstAfs(.{
        .Context = &media,
        .Read = block,
        .BlockBytes = media.BlockSize,
        .LastLBA = media.LastBlock,
    }, scratch.Data[0..scratch.Size]);
    if (!efi.buffer.release(services, scratch)) return error.ReleaseFailed;
    if (!media.isCurrent()) return error.MediaChanged;
    const checked = volume catch |failure| return switch (failure) {
        error.AmbiguousPartition => error.AmbiguousPartition,
        error.HeaderChecksum => error.HeaderChecksum,
        error.InvalidBuffer => error.InvalidBuffer,
        error.InvalidHeader => error.InvalidHeader,
        error.InvalidSource => error.InvalidSource,
        error.InvalidTable => error.InvalidTable,
        error.MediaChanged => error.MediaChanged,
        error.TableChecksum => error.TableChecksum,
        else => error.ReadFailed,
    };
    return if (checked) |value| .{ .Media = media, .Volume = value } else null;
}

fn block(context: *anyopaque, lba: u64, buffer: []u8) !void {
    const media: *const MediaSnapshot = @ptrCast(@alignCast(context));
    try media.readChecked(lba, buffer);
}
