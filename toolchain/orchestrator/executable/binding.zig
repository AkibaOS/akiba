//! Bind An Ordinary Zig Application To The Native Entry

const std = @import("std");

const names = @import("../strings/names.zig");
const native = @import("native.zig");
const paths = @import("../strings/paths.zig");

pub fn module(builder: *std.Build, sdk: *std.Build.Module, program: *std.Build.Module, pic: bool) *std.Build.Module {
    const root = builder.createModule(.{
        .root_source_file = builder.path(paths.ZIG_MAIN_BINDING),
        .target = native.target(builder),
        .optimize = .ReleaseSafe,
        .code_model = .small,
        .pic = pic,
        .red_zone = false,
        .strip = true,
    });
    root.addImport(names.MODULE_BINARY, program);
    root.addImport(names.MODULE_SDK, sdk);
    return root;
}
