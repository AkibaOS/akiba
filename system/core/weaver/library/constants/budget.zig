//! Weaver Dependency Snapshot Budget

const sizes = @import("common").constants.memory.sizes;

pub const MAX_SNAPSHOT_BYTES: usize = 64 * sizes.MEGABYTE;
