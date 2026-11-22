//! Canonical File And Directory Entries In A Stage Plan

pub const Entry = struct {
    Name: []const u8,
    Directory: bool,
};
