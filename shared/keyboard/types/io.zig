//! I8042 Probe Input And Output Operations

pub const Source = struct {
    Context: ?*anyopaque = null,
    Status: *const fn (?*anyopaque) u8,
    Read: *const fn (?*anyopaque) u8,
    Command: *const fn (?*anyopaque, u8) void,
    Write: *const fn (?*anyopaque, u8) void,
};
