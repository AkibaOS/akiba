//! Public Device Identity And Provider Protocol Types

const limits = @import("sdk").device.constants.selector;
const selector = @import("sdk").device.types.selector;

pub const Interface = enum(u64) { Keyboard = 0, Display = 1, Block = 2 };

pub const Identity = extern struct {
    Interface: u64,
    Count: u64 = 0,
    Facts: [limits.MAX_FACTS]selector.Fact = @splat(.{}),
};

pub const View = struct {
    Interface: Interface,
    Facts: []const selector.Fact,
};

pub const Protocol = struct {
    Name: []const u8,
    Version: u64,
};
