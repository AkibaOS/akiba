//! Link A Native Position Independent Executable

const std = @import("std");

const binding = @import("binding.zig");
const linker = @import("../strings/linker.zig");
const names = @import("../strings/names.zig");
const types = @import("../types/modules/dependencies.zig");

const Definition = @import("../types/executable/definition.zig").Definition;

pub fn artifact(builder: *std.Build, modules: types.Modules, definition: Definition, source: *std.Build.Module) std.Build.LazyPath {
    const object = builder.addObject(.{
        .name = definition.Name,
        .root_module = binding.module(builder, modules.Sdk, source, true),
        .use_llvm = true,
    });
    object.bundle_compiler_rt = true;
    object.link_function_sections = true;
    object.link_data_sections = true;
    const link = builder.addSystemCommand(&.{builder.graph.zig_exe});
    link.addArgs(&linker.NATIVE_PIE);
    link.addArgs(&.{ names.ENTRY_BINARY, linker.OUTPUT });
    const executable = link.addOutputFileArg(definition.Name);
    link.addFileArg(object.getEmittedBin());
    link.addFileArg(modules.BinaryEntry);
    return executable;
}
