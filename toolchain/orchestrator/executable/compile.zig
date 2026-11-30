//! Link Native Executables With Their Declared Fixed Layout

const std = @import("std");

const binding = @import("binding.zig");
const names = @import("../strings/names.zig");
const paths = @import("../strings/paths.zig");
const types = @import("../types/modules/dependencies.zig");

const Definition = @import("../types/executable/definition.zig").Definition;

pub fn project(builder: *std.Build, sdk: *std.Build.Module, path: []const u8) *std.Build.Module {
    const root = builder.createModule(.{ .root_source_file = builder.path(path) });
    root.addImport(names.MODULE_PROJECT, root);
    root.addImport(names.MODULE_SDK, sdk);
    return root;
}

pub fn program(builder: *std.Build, modules: types.Modules, definition: Definition) *std.Build.Module {
    const path = definition.Source orelse return project(builder, modules.Sdk, definition.Root);
    const owner = builder.createModule(.{ .root_source_file = builder.path(definition.Root) });
    owner.addImport(definition.Name, owner);
    owner.addImport(names.MODULE_COMMON, modules.Common);
    owner.addImport(names.MODULE_SHARED, modules.Shared);
    owner.addImport(names.MODULE_SDK, modules.Sdk);
    const source = builder.createModule(.{ .root_source_file = builder.path(path) });
    source.addImport(definition.Name, owner);
    source.addImport(names.MODULE_COMMON, modules.Common);
    source.addImport(names.MODULE_SHARED, modules.Shared);
    source.addImport(names.MODULE_SDK, modules.Sdk);
    return source;
}

pub fn artifact(builder: *std.Build, modules: types.Modules, definition: Definition, source: *std.Build.Module) *std.Build.Step.Compile {
    const executable = builder.addExecutable(.{
        .name = definition.Name,
        .root_module = binding.module(builder, modules.Sdk, source, false),
        .linkage = .static,
        .use_llvm = true,
        .use_lld = true,
    });
    executable.root_module.addObjectFile(modules.BinaryEntry);
    executable.entry = .{ .symbol_name = names.ENTRY_BINARY };
    executable.pie = false;
    executable.bundle_compiler_rt = true;
    executable.setLinkerScript(builder.path(switch (definition.Profile) {
        .Fixed => paths.BINARY_LINKER,
        .Init => paths.PULSE_LINKER,
        .Dynamic => unreachable,
    }));
    return executable;
}
