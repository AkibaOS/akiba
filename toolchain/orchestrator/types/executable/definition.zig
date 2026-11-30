//! Native Build Roots Profiles And Deployment Destinations

const Kind = @import("../../../../shared/location/types/installed/location.zig").Kind;
const Profile = @import("../../../../shared/bundle/types/manifest/recipe.zig").Profile;

pub const Destination = union(enum) {
    Core: []const u8,
    Package: Kind,
};

pub const Definition = struct {
    Name: []const u8,
    Root: []const u8,
    Source: ?[]const u8 = null,
    Profile: Profile = .Dynamic,
    Destination: Destination,
};
