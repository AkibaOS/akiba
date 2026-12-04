//! Ranked Installed Driver Selection

const Rank = @import("sdk").device.types.selector.Rank;

pub const Choice = struct {
    Identity: []const u8,
    Rank: Rank,
};
