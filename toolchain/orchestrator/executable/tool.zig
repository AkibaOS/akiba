//! Build The Standalone Hosted Compiler With Shared Native Options

const std = @import("std");

const messages = @import("../strings/executable/messages.zig");
const names = @import("../strings/names.zig");
const paths = @import("../strings/paths.zig");

const Modules = @import("../types/modules/dependencies.zig").Modules;

pub fn artifact(builder: *std.Build, modules: Modules) *std.Build.Step.Compile {
    const implementation = builder.createModule(.{ .root_source_file = builder.path(paths.MKBINARY_ROOT) });
    implementation.addImport(names.EXECUTABLE_MKBINARY, implementation);
    implementation.addImport(names.MODULE_COMMON, modules.Common);
    implementation.addImport(names.MODULE_SHARED, modules.Shared);
    implementation.addImport(names.MODULE_SDK, modules.Sdk);
    inline for (.{
        .{ names.MODULE_NATIVE_COMPILER, paths.NATIVE_COMPILER_OPTIONS },
        .{ names.MODULE_NATIVE_LINKER, paths.NATIVE_LINKER_OPTIONS },
        .{ names.MODULE_NATIVE_SDK, paths.NATIVE_SDK_PATHS },
        .{ names.MODULE_NATIVE_NAMES, paths.NATIVE_NAMES },
    }) |dependency| {
        implementation.addImport(dependency[0], builder.createModule(.{ .root_source_file = builder.path(dependency[1]) }));
    }
    const root = builder.createModule(.{
        .root_source_file = builder.path(paths.MKBINARY_ENTRY),
        .target = builder.graph.host,
        .optimize = .ReleaseSafe,
    });
    root.addImport(names.EXECUTABLE_MKBINARY, implementation);
    return builder.addExecutable(.{ .name = names.EXECUTABLE_MKBINARY, .root_module = root });
}

pub fn install(builder: *std.Build, executable: *std.Build.Step.Compile) void {
    const target = builder.step(names.EXECUTABLE_MKBINARY, messages.COMPILER_DESCRIPTION);
    target.dependOn(&builder.addInstallArtifact(executable, .{}).step);
}
