//! One Native Declaration Per First Party Executable

const Interface = @import("../../../../shared/bundle/types/manifest/descriptor.zig").Interface;
const Kind = @import("../../../../shared/device/types/instance.zig").Kind;
const Recipe = @import("../../../../shared/bundle/types/manifest/recipe.zig").Recipe;

pub const Provider = struct {
    Interface: Interface,
    Version: u64,
};

pub const Definition = struct {
    Name: []const u8,
    Root: []const u8,
    Source: []const u8,
    Recipe: Recipe,
    Provides: ?Provider = null,
    Matches: ?Kind = null,
    Install: ?[]const u8 = null,
};
