//! Assemble A Static Bootstrap Persona ELF

const std = @import("std");

const entry = @import("../executable/executable.zig");
const names = @import("../strings/names.zig");
const types = @import("../types/modules/dependencies.zig");

const Definition = @import("../types/persona/definition.zig").Definition;

pub fn program(builder: *std.Build, modules: types.Modules, definition: Definition) *std.Build.Module {
    const owner = builder.createModule(.{ .root_source_file = builder.path(definition.Root) });
    owner.addImport(definition.Name, owner);
    owner.addImport(names.MODULE_COMMON, modules.Common);
    owner.addImport(names.MODULE_SHARED, modules.Shared);
    owner.addImport(names.MODULE_SDK, modules.Sdk);
    const source = builder.createModule(.{ .root_source_file = builder.path(definition.Source) });
    source.addImport(definition.Name, owner);
    source.addImport(names.MODULE_COMMON, modules.Common);
    source.addImport(names.MODULE_SHARED, modules.Shared);
    source.addImport(names.MODULE_SDK, modules.Sdk);
    return source;
}

pub fn artifact(builder: *std.Build, modules: types.Modules, definition: Definition, source: *std.Build.Module) *std.Build.Step.Compile {
    const executable = builder.addExecutable(.{
        .name = definition.Name,
        .root_module = entry.binding.module(builder, modules.Sdk, source, false),
        .linkage = .static,
        .use_llvm = true,
        .use_lld = true,
    });
    executable.root_module.addObjectFile(modules.BinaryEntry);
    executable.entry = .{ .symbol_name = names.ENTRY_BINARY };
    executable.pie = false;
    executable.bundle_compiler_rt = true;
    if (definition.Linker) |script| executable.setLinkerScript(builder.path(script));
    return executable;
}
