//! Tracked Host Resource Stage Input

const std = @import("std");

pub const Resource = struct {
    Path: []const u8,
    File: ?std.Build.LazyPath,
};
