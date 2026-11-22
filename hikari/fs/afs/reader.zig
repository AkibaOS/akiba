//! Use Shared Read Only AFS Through Live Aligned EFI Block I/O

const std = @import("std");

const afs = @import("shared").afs;
const catalog = @import("shared").afs.read.catalog;
const efi = @import("hikari").efi;

const BlockError = afs.errors.block.BlockError;
const Catalog = afs.types.reader.Catalog;
const MediaSnapshot = @import("hikari").disk.types.media.MediaSnapshot;
const Node = afs.types.btree.records.NodeDescriptor;
const ReadError = @import("hikari").fs.errors.afs.reader.ReadError;
const Reader = @import("hikari").fs.types.afs.reader.Reader;
const SharedError = afs.errors.read.transfers.ReadError;
const Unit = afs.types.catalog.UnitRecord;

pub fn initialize(self: *Reader, snapshot: MediaSnapshot, first_lba: u64, last_lba: u64) ReadError!void {
    if (!self.CellAllocation.Pool.isEmpty()) return error.AllocationFailed;
    if (!snapshot.isCurrent()) return error.ReadFailed;
    if (snapshot.BlockSize == 0 or snapshot.BlockSize > afs.constants.sizes.MAXIMUM_CELL_SIZE or first_lba == 0) return error.InvalidVolumeHeader;
    if (!efi.buffer.allocate(self.BootServices, snapshot.BlockSize, snapshot.IOAlign, &self.CellAllocation)) return error.AllocationFailed;
    var media = snapshot;
    const volume = afs.read.sectors.open(.{
        .Context = &media,
        .Read = sector,
        .BlockBytes = media.BlockSize,
        .LastLBA = media.LastBlock,
    }, first_lba, last_lba, scratch(self)) catch |failure| return translate(failure);
    if (volume.CellSize != snapshot.BlockSize) {
        if (!efi.buffer.release(self.BootServices, &self.CellAllocation)) return error.ReleaseFailed;
        if (!efi.buffer.allocate(self.BootServices, volume.CellSize, snapshot.IOAlign, &self.CellAllocation)) return error.AllocationFailed;
    }
    self.Media = snapshot;
    self.PartitionStartLBA = first_lba;
    self.PartitionEndLBA = last_lba;
    const mounted = catalog.mountHeader(.{
        .Context = self,
        .ReadFn = cell,
        .CellSize = volume.CellSize,
        .TotalCells = volume.TotalCells,
    }, volume.Header, scratch(self)) catch |failure| return if (failure == error.InvalidCatalog) error.InvalidVolumeHeader else translate(failure);
    if (!self.Media.isCurrent()) return error.ReadFailed;
    self.Catalog = mounted;
}

pub fn deinitialize(self: *Reader) bool {
    self.Catalog = null;
    return efi.buffer.release(self.BootServices, &self.CellAllocation);
}

pub fn openLocation(self: *Reader, path: []const u8) ReadError!Unit {
    const mounted = try mountedCatalog(self);
    return (catalog.openLocation(&mounted, path, scratch(self)) catch |failure| return translate(failure)) orelse error.NotFound;
}

pub fn nodeBytes(self: *Reader, index: u32) ReadError![]const u8 {
    const mounted = try mountedCatalog(self);
    return catalog.nodeAt(&mounted, index, scratch(self)) catch |failure| return translate(failure);
}

pub fn readNode(self: *Reader, index: u32) ReadError!Node {
    const bytes = try nodeBytes(self, index);
    return @as(*align(1) const Node, @ptrCast(bytes.ptr)).*;
}

pub fn readUnit(self: *Reader, unit: *const Unit, buffer: [*]u8, maximum: u64) ReadError!u64 {
    const mounted = try mountedCatalog(self);
    const length = std.math.cast(usize, unit.DataChannel.LogicalSize) orelse return error.UnitTooLarge;
    if (length > maximum) return error.UnitTooLarge;
    const bytes = afs.read.unit.readUnitInlineSpans(&mounted.Reader, &unit.DataChannel, buffer[0..length], scratch(self)) catch |failure| return translate(failure);
    if (bytes != length) return if (mounted.Volume.SpanOverflowSpan.isEmpty()) error.InvalidSpan else error.UnsupportedSpans;
    return bytes;
}

pub fn readUnitToAllocated(self: *Reader, unit: *const Unit, maximum: u64, owner: *efi.types.buffer.claims.PoolClaim) ReadError![]u8 {
    const mounted = try mountedCatalog(self);
    const length = std.math.cast(usize, unit.DataChannel.LogicalSize) orelse return error.UnitTooLarge;
    const capacity = std.math.mul(u64, mounted.Reader.TotalCells, mounted.Reader.CellSize) catch return error.InvalidSpan;
    if (length == 0 or length > maximum or length > capacity) return error.UnitTooLarge;
    _ = afs.read.unit.size(&mounted.Reader, &unit.DataChannel) catch |failure| return translate(failure);
    if (!efi.buffer.allocatePool(self.BootServices, length, owner)) return error.AllocationFailed;
    const buffer = owner.Allocation.?;
    const completed = try readUnit(self, unit, buffer, length);
    return buffer[0..@intCast(completed)];
}

pub fn mountedCatalog(self: *Reader) ReadError!Catalog {
    var mounted = self.Catalog orelse return error.ReadFailed;
    if (!self.Media.isCurrent()) return error.ReadFailed;
    mounted.Reader.Context = self;
    return mounted;
}

fn scratch(self: *const Reader) []u8 {
    return self.CellAllocation.Data[0..self.CellAllocation.Size];
}

fn sector(context: *anyopaque, lba: u64, output: []u8) !void {
    const media: *const MediaSnapshot = @ptrCast(@alignCast(context));
    try media.readChecked(lba, output);
}

fn cell(context: *anyopaque, number: u64, output: []u8) BlockError!void {
    const self: *const Reader = @ptrCast(@alignCast(context));
    const lba = afs.read.bounds.cellLBA(self.PartitionStartLBA, self.PartitionEndLBA, self.Media.BlockSize, @intCast(output.len), number, output.len) orelse
        return error.OutOfBounds;
    self.Media.readChecked(lba, output) catch return error.ReadFailed;
}

fn translate(failure: SharedError) ReadError {
    return switch (failure) {
        error.ReadFailed => error.ReadFailed,
        error.UnitTooLarge => error.UnitTooLarge,
        error.InvalidSpan, error.InvalidOffset, error.BufferTooSmall => error.InvalidSpan,
        error.InvalidVolumeHeader => error.InvalidVolumeHeader,
        error.InvalidCatalog => error.BTreeError,
        error.InvalidIdentity => error.InvalidIdentity,
        error.MissingStack => error.NotFound,
        error.NotAStack => error.NotAStack,
    };
}
