//! Remember One Owned Unit Record For The Read Only Mounted Catalog

const limits = @import("../../constants/cache.zig");

const UnitRecord = @import("sdk").afs.types.catalog.UnitRecord;

pub const RecentUnit = struct {
    Path: [limits.PATH_BYTES]u8 = undefined,
    Length: usize = 0,
    Record: UnitRecord = undefined,
};
