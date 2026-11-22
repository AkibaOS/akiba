//! Pack Only Loaded Diagnostic Kernel Data

const std = @import("std");

const names = @import("../strings/names.zig");
const paths = @import("../strings/paths.zig");

pub fn compact(builder: *std.Build, shared: *std.Build.Module, source: std.Build.LazyPath) std.Build.LazyPath {
    const tool_module = builder.createModule(.{
        .root_source_file = builder.path(paths.DIAGNOSTIC_TRIM_ROOT),
        .target = builder.graph.host,
        .optimize = .ReleaseSafe,
    });
    tool_module.addImport(names.MODULE_SHARED, shared);
    const tool = builder.addExecutable(.{ .name = names.EXECUTABLE_DIAGNOSTIC_TRIM, .root_module = tool_module });
    const run = builder.addRunArtifact(tool);
    run.addFileArg(source);
    return run.addOutputFileArg(names.EXECUTABLE_GUEST);
}
