//! Typed Native Build Contracts Independent Of Device Assignment

pub const BinaryType = enum { Cli, Gui, Service, Driver };
pub const Profile = enum { Dynamic, Fixed, Init };
pub const Target = union(enum) { Init, Binary: BinaryType };

pub const Recipe = struct {
    Target: Target,
    Profile: Profile = .Dynamic,

    pub fn validate(self: Recipe) error{ UnsupportedType, IncompatibleProfile }!void {
        switch (self.Target) {
            .Init => if (self.Profile != .Init) return error.IncompatibleProfile,
            .Binary => |kind| {
                if (kind == .Gui) return error.UnsupportedType;
                if (self.Profile == .Init) return error.IncompatibleProfile;
            },
        }
    }
};
