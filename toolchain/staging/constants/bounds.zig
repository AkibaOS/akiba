//! Bounds For Host Stage Paths And Scratch Reservation

const std = @import("std");

pub const MOVE_RETRIES: usize = 40;
pub const MOVE_DELAY_NS: u64 = 50 * std.time.ns_per_ms;
pub const PATH_BYTES: usize = 4096;
pub const RECIPE_BYTES: usize = 4 * 1024 * 1024;
pub const COMPONENT_BYTES: usize = 256;
pub const TEMPORARY_ATTEMPTS: usize = 32;
pub const COMPARE_BYTES: usize = 32 * 1024;
