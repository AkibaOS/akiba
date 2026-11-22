//! Manifest Versions And Installed Bundle Bounds

pub const VERSION: u64 = 1;
pub const ABI = @import("sdk").entry.constants.record.layout.VERSION;
pub const MAX_MANIFEST_BYTES: usize = 4096;
pub const MAX_EXECUTABLE_BYTES: usize = 64 * 1024 * 1024;
pub const MAX_DIRECTORY_ENTRIES: usize = 1024;
