//! Bounded Physical ACPI Table Source

pub const Source = struct {
    Context: *const anyopaque,
    Read: *const fn (*const anyopaque, u64, usize) ?[]const u8,
};
