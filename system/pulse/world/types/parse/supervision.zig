//! Typed World Rules With Owned Policy Text

const std = @import("std");

const defaults = @import("pulse").world.constants.defaults;

const Interface = @import("shared").bundle.types.manifest.descriptor.Interface;

pub const Role = union(enum) { Service: []const u8, Provider: Interface };

pub const Rule = struct {
    Name: []const u8,
    Role: Role,
    After: []const []const u8 = &.{},
    Parameters: []const u8 = &.{},
    Preferred: ?[]const u8 = null,
    Enabled: bool = true,
    Required: bool = true,
    Controller: bool = false,
    Restarts: u64 = 0,
    Timeout: u64 = defaults.TIMEOUT_TICKS,
};

pub const World = struct {
    Arena: std.heap.ArenaAllocator,
    Rules: []const Rule,
    Order: []const usize,

    pub fn deinit(self: *World) void {
        self.Arena.deinit();
        self.* = undefined;
    }
};
