//! Cache A Complete Stage From The Exact Tracked Inputs

const std = @import("std");

const Resource = @import("../resource.zig").Resource;

pub const Assembly = struct {
    Step: std.Build.Step,
    Inputs: []const Resource,
    Tool: std.Build.LazyPath,
    Output: std.Build.GeneratedFile,
};
