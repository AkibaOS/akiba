//! Bounds For Host Stage Paths And Scratch Reservation

pub const PATH_BYTES: usize = 4096;
pub const RECIPE_BYTES: usize = 4 * 1024 * 1024;
pub const COMPONENT_BYTES: usize = 256;
pub const TEMPORARY_ATTEMPTS: usize = 32;
pub const COMPARE_BYTES: usize = 32 * 1024;
