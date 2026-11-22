//! Built Executables And Their Typed Manifest Artifacts

const std = @import("std");

const declarations = @import("../../constants/executable/catalog.zig");

pub const ID = std.meta.FieldEnum(@TypeOf(declarations.BINARIES));

pub const Output = struct {
    Path: []const u8,
    File: std.Build.LazyPath,
};

pub const Collection = struct {
    Files: [std.enums.values(ID).len]std.Build.LazyPath = undefined,
    Manifests: [std.enums.values(ID).len]?std.Build.LazyPath = @splat(null),

    pub fn file(self: *const Collection, identifier: ID) std.Build.LazyPath {
        return self.Files[@intFromEnum(identifier)];
    }

    pub fn manifest(self: *const Collection, identifier: ID) ?std.Build.LazyPath {
        return self.Manifests[@intFromEnum(identifier)];
    }
};
