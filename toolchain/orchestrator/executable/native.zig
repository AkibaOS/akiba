//! Produce The Reusable x86-64 Native Entry Object

const std = @import("std");

const compiler = @import("../strings/compiler.zig");
const names = @import("../strings/names.zig");
const paths = @import("../strings/paths.zig");

pub fn target(builder: *std.Build) std.Build.ResolvedTarget {
    return builder.resolveTargetQuery(.{ .cpu_arch = compiler.ARCH, .os_tag = compiler.OS, .abi = compiler.ABI, .ofmt = .elf });
}

pub fn exportSdk(builder: *std.Build, entry: std.Build.LazyPath) void {
    const step = builder.step(names.STEP_SDK, names.SDK_DESCRIPTION);
    step.dependOn(&builder.addInstallDirectory(.{
        .source_dir = builder.path(paths.SDK_DIRECTORY),
        .install_dir = .prefix,
        .install_subdir = paths.SDK_DIRECTORY,
    }).step);
    step.dependOn(&builder.addInstallFile(entry, paths.SDK_ENTRY_OBJECT).step);
}

pub fn object(builder: *std.Build) std.Build.LazyPath {
    const assembly = builder.createModule(.{ .root_source_file = builder.path(paths.BINARY_ASSEMBLY_ROOT) });
    const module = builder.createModule(.{
        .root_source_file = builder.path(paths.BINARY_ENTRY_SOURCE),
        .target = target(builder),
        .optimize = compiler.OPTIMIZE,
        .code_model = compiler.CODE_MODEL,
        .pic = true,
        .red_zone = compiler.RED_ZONE,
        .strip = compiler.STRIP,
    });
    module.addImport(names.MODULE_BINARY_ASSEMBLY, assembly);
    return builder.addObject(.{ .name = names.OBJECT_ENTRY, .root_module = module, .use_llvm = true }).getEmittedBin();
}
