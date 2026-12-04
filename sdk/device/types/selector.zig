//! Typed Properties And Canonical Device Match Facts

const limits = @import("sdk").device.constants.selector;

pub const Tag = enum(u8) { Text, Unsigned, Flag };

pub const Value = union(Tag) { Text: []const u8, Unsigned: u64, Flag: bool };

pub const Field = struct {
    Name: []const u8,
    Value: Value,
};

pub const Selector = extern struct {
    Size: u8 = 0,
    Bytes: [limits.MAX_BYTES]u8 = @splat(0),
};

pub const Tier = enum(u8) { Compatible, Hardware };

pub const Fact = extern struct {
    Tier: u8 = 0,
    Key: Selector = .{},
};

pub const Rank = struct {
    Tier: Tier,
    Position: usize,

    pub fn stronger(left: Rank, right: Rank) bool {
        if (left.Tier != right.Tier) return @intFromEnum(left.Tier) > @intFromEnum(right.Tier);
        return left.Position < right.Position;
    }

    pub fn same(left: Rank, right: Rank) bool {
        return left.Tier == right.Tier and left.Position == right.Position;
    }
};
