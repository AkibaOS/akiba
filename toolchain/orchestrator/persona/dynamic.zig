//! Link An Installed Persona Binary For The Native ELF Loader

const std = @import("std");

const entry = @import("../executable/executable.zig");
const linker = @import("../strings/linker.zig");
const names = @import("../strings/names.zig");
const types = @import("../types/modules/dependencies.zig");

const Definition = @import("../types/persona/definition.zig").Definition;

pub fn artifact(builder: *std.Build, modules: types.Modules, definition: Definition, source: *std.Build.Module) std.Build.LazyPath {
    const object = builder.addObject(.{
        .name = definition.Name,
        .root_module = entry.binding.module(builder, modules.Sdk, source, true),
        .use_llvm = true,
    });
    object.bundle_compiler_rt = true;
    object.link_function_sections = true;
    object.link_data_sections = true;
    const link = builder.addSystemCommand(&.{
        builder.graph.zig_exe,
        linker.LLD,
        linker.PIE,
        linker.NATIVE,
        linker.SYSV_HASH,
        linker.COLLECT_SECTIONS,
        linker.STRIP_SYMBOLS,
        linker.LINK_OPTION,
        linker.EAGER,
        linker.ENTRY,
        names.ENTRY_BINARY,
        linker.OUTPUT,
    });
    const executable = link.addOutputFileArg(definition.Name);
    link.addFileArg(object.getEmittedBin());
    link.addFileArg(modules.BinaryEntry);
    return executable;
}
