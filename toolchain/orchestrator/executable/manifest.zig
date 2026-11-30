//! Use The Manifest Owned By Each Packaged Native Project

const std = @import("std");

const installed = @import("../../../shared/location/strings/installed/paths.zig");

const Definition = @import("../types/executable/definition.zig").Definition;

pub fn source(builder: *std.Build, comptime definition: Definition) ?std.Build.LazyPath {
    if (definition.Destination != .Package) return null;
    const directory = comptime std.fs.path.dirname(definition.Root).?;
    return builder.path(comptime directory ++ "/" ++ installed.MANIFEST_UNIT);
}
