//! Validate The Supported ATA Identify Geometry

const std = @import("std");

const ata = @import("sdk").storage.constants.identify;
const wire = @import("sdk").storage.constants.postman;

const IdentifyError = @import("sdk").storage.errors.identify.IdentifyError;

pub fn capacity(identity: *const [wire.SECTOR_BYTES]u8) IdentifyError!u64 {
    const features = std.mem.readInt(u16, identity[ata.FEATURES_OFFSET..][0..2], .little);
    if (features & ata.WORD_VALID_MASK != ata.WORD_VALID or features & ata.LBA48 == 0) return error.UnsupportedDisk;
    const geometry = std.mem.readInt(u16, identity[ata.GEOMETRY_OFFSET..][0..2], .little);
    if (geometry & ata.WORD_VALID_MASK == ata.WORD_VALID and geometry & ata.LONG_LOGICAL_SECTOR != 0)
        return error.UnsupportedSectorSize;
    const count = std.mem.readInt(u64, identity[ata.CAPACITY_OFFSET..][0..8], .little);
    if (count == 0 or count > ata.LBA_LIMIT) return error.UnsupportedDisk;
    return count;
}
