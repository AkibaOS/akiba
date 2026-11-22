//! Build Each Declared Executable And Manifest Once

const std = @import("std");

const asset = @import("../../../shared/pulse/strings/bootstrap.zig");
const compile = @import("compile.zig");
const declarations = @import("../constants/executable/catalog.zig");
const dynamic = @import("dynamic.zig");
const manifest = @import("manifest.zig");
const messages = @import("../strings/executable/messages.zig");
const names = @import("../strings/names.zig");

const Collection = @import("../types/executable/artifacts.zig").Collection;
const Definition = @import("../types/executable/definition.zig").Definition;
const ID = @import("../types/executable/artifacts.zig").ID;
const Modules = @import("../types/modules/dependencies.zig").Modules;
const Output = @import("../types/executable/artifacts.zig").Output;

comptime {
    const fields = std.meta.fields(@TypeOf(declarations.BINARIES));
    const pulse = @intFromEnum(ID.Pulse);
    if (pulse <= @intFromEnum(ID.Weaver) or pulse <= @intFromEnum(ID.Ahci) or pulse <= @intFromEnum(ID.Afs)) @compileError(messages.INVALID_ORDER);
    for (fields, 0..) |field, index| {
        const definition = @field(declarations.BINARIES, field.name);
        definition.Recipe.validate() catch @compileError(messages.INVALID_RECIPE);
        if (definition.Recipe.Target == .Init and (definition.Provides != null or definition.Matches != null)) @compileError(messages.INVALID_RECIPE);
        for (fields[0..index]) |earlier| {
            const previous = @field(declarations.BINARIES, earlier.name);
            if (std.mem.eql(u8, definition.Name, previous.Name)) @compileError(messages.INVALID_ORDER);
            if (definition.Install) |path| if (previous.Install) |other| {
                if (std.mem.eql(u8, path, other)) @compileError(messages.DUPLICATE_INSTALL);
            };
        }
    }
}

pub fn build(builder: *std.Build, modules: Modules) Collection {
    var result: Collection = .{};
    const manifests = builder.addWriteFiles();
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        const definition = @field(declarations.BINARIES, field.name);
        const source = compile.program(builder, modules, definition);
        if (definition.Recipe.Profile == .Init) embed(source, &result);
        const index = @intFromEnum(@field(ID, field.name));
        result.Files[index] = switch (definition.Recipe.Profile) {
            .Fixed, .Init => compile.artifact(builder, modules, definition, source).getEmittedBin(),
            .Dynamic => dynamic.artifact(builder, modules, definition, source),
        };
        result.Manifests[index] = manifest.add(builder, manifests, definition);
    }
    return result;
}

pub fn install(builder: *std.Build, artifacts: *const Collection) *std.Build.Step {
    const group = builder.step(names.STEP_BINARIES, messages.DESCRIPTION);
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        const definition = @field(declarations.BINARIES, field.name);
        if (definition.Install) |path| {
            const copy = builder.addInstallFile(artifacts.file(@field(ID, field.name)), path);
            group.dependOn(&copy.step);
            builder.step(definition.Name, builder.fmt(messages.INSTALL, .{definition.Name})).dependOn(&copy.step);
        }
    }
    return group;
}

pub fn outputs(builder: *std.Build, artifacts: *const Collection, prefix: []const Output) []const Output {
    var count = prefix.len;
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        if (@field(declarations.BINARIES, field.name).Install != null) count += 1;
    }
    const result = builder.allocator.alloc(Output, count) catch @panic(messages.OUT_OF_MEMORY);
    @memcpy(result[0..prefix.len], prefix);
    var index = prefix.len;
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        if (@field(declarations.BINARIES, field.name).Install) |path| {
            result[index] = .{ .Path = path, .File = artifacts.file(@field(ID, field.name)) };
            index += 1;
        }
    }
    return result;
}

fn embed(source: *std.Build.Module, artifacts: *const Collection) void {
    source.addAnonymousImport(asset.WEAVER_IMPORT, .{ .root_source_file = artifacts.file(.Weaver) });
    source.addAnonymousImport(asset.AHCI_IMPORT, .{ .root_source_file = artifacts.file(.Ahci) });
    source.addAnonymousImport(asset.AFS_IMPORT, .{ .root_source_file = artifacts.file(.Afs) });
}
