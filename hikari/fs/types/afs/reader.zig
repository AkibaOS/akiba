//! Firmware Ownership For A Shared Mounted AFS Catalog

const afs = @import("shared").afs;
const efi = @import("hikari").efi;
const operations = @import("hikari").fs.afs.reader;

const MediaSnapshot = @import("hikari").disk.types.media.MediaSnapshot;

pub const Reader = struct {
    BootServices: *efi.types.services.boot.BootServices,
    Media: MediaSnapshot = undefined,
    PartitionStartLBA: u64 = 0,
    PartitionEndLBA: u64 = 0,
    Catalog: ?afs.types.reader.Catalog = null,
    CellAllocation: efi.types.buffer.claims.AlignedBuffer = .{},

    pub const initialize = operations.initialize;
    pub const deinitialize = operations.deinitialize;
    pub const mountedCatalog = operations.mountedCatalog;
    pub const openLocation = operations.openLocation;
    pub const nodeBytes = operations.nodeBytes;
    pub const readNode = operations.readNode;
    pub const readUnit = operations.readUnit;
    pub const readUnitToAllocated = operations.readUnitToAllocated;
};
