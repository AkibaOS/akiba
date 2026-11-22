//! Tracked Host Resource Stage Input

const std = @import("std");

pub const Resource = struct {
    Path: []const u8,
    File: ?std.Build.LazyPath,
};

pub const Collection = struct {
    Builder: *std.Build,
    Skip: ?[]const u8,
    Entries: std.ArrayList(Resource) = .empty,
};
