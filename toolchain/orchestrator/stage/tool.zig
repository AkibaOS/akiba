//! Build The Portable Staging And Publication Host Tool

const std = @import("std");

const names = @import("../strings/names.zig");
const paths = @import("../strings/paths.zig");

const Modules = @import("../types/modules/dependencies.zig").Modules;

pub fn artifact(builder: *std.Build, modules: Modules) *std.Build.Step.Compile {
    const implementation = builder.createModule(.{ .root_source_file = builder.path(paths.STAGING_ROOT) });
    implementation.addImport(names.EXECUTABLE_STAGING, implementation);
    implementation.addImport(names.MODULE_SHARED, modules.Shared);
    const root = builder.createModule(.{
        .root_source_file = builder.path(paths.STAGING_ENTRY),
        .target = builder.graph.host,
        .optimize = .ReleaseSafe,
    });
    root.addImport(names.EXECUTABLE_STAGING, implementation);
    return builder.addExecutable(.{ .name = names.EXECUTABLE_STAGING, .root_module = root });
}
