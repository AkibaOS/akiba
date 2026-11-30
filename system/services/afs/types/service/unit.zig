//! Remember One Owned Unit Record For The Read Only Mounted Catalog

const limits = @import("shared").location.constants.installed.identity;

const UnitRecord = @import("shared").afs.types.catalog.UnitRecord;

pub const RecentUnit = struct {
    Path: [limits.MAX_PATH_BYTES]u8 = undefined,
    Length: usize = 0,
    Record: UnitRecord = undefined,
};
