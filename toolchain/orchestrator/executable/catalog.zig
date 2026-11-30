//! Build Each Declared Executable And Manifest Once

const std = @import("std");

const asset = @import("../../../shared/pulse/strings/bootstrap.zig");
const commands = @import("../../mkbinary/strings/command.zig");
const compile = @import("compile.zig");
const declarations = @import("../constants/executable/catalog.zig");
const dynamic = @import("dynamic.zig");
const installed = @import("../../../shared/location/strings/installed/paths.zig");
const manifest = @import("manifest.zig");
const messages = @import("../strings/executable/messages.zig");
const names = @import("../strings/names.zig");

const BinaryType = @import("../../../shared/bundle/types/manifest/recipe.zig").BinaryType;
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
        if (definition.Profile == .Init and (!std.mem.eql(u8, definition.Name, names.EXECUTABLE_PULSE) or
            definition.Destination != .Core or definition.Destination.Core == null)) @compileError(messages.INVALID_RECIPE);
        if (definition.Destination == .Core and definition.Profile == .Dynamic) @compileError(messages.INVALID_RECIPE);
        for (fields[0..index]) |earlier| {
            const previous = @field(declarations.BINARIES, earlier.name);
            if (std.mem.eql(u8, definition.Name, previous.Name)) @compileError(messages.INVALID_ORDER);
            if (installedPath(definition)) |path| if (installedPath(previous)) |other| {
                if (std.mem.eql(u8, path, other)) @compileError(messages.DUPLICATE_INSTALL);
            };
        }
    }
}

pub fn build(builder: *std.Build, modules: Modules) Collection {
    var result: Collection = .{};
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        const definition = @field(declarations.BINARIES, field.name);
        const source = compile.program(builder, modules, definition);
        if (definition.Profile == .Init) embed(source, &result);
        const index = @intFromEnum(@field(ID, field.name));
        result.Files[index] = switch (definition.Profile) {
            .Fixed, .Init => compile.artifact(builder, modules, definition, source).getEmittedBin(),
            .Dynamic => dynamic.artifact(builder, modules, definition.Name, source, &.{}),
        };
        result.Manifests[index] = manifest.source(builder, definition);
    }
    return result;
}

pub fn install(builder: *std.Build, artifacts: *const Collection) *std.Build.Step {
    const group = builder.step(names.STEP_BINARIES, messages.DESCRIPTION);
    for (outputs(builder, artifacts, &.{})) |entry| {
        const copy = builder.addInstallFile(entry.File, entry.Path);
        group.dependOn(&copy.step);
    }
    return group;
}

pub fn outputs(builder: *std.Build, artifacts: *const Collection, prefix: []const Output) []const Output {
    var result: std.ArrayList(Output) = .empty;
    result.appendSlice(builder.allocator, prefix) catch @panic(messages.OUT_OF_MEMORY);
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        const definition = @field(declarations.BINARIES, field.name);
        if (comptime installedPath(definition)) |path| {
            const identifier = @field(ID, field.name);
            if (definition.Destination == .Core) {
                add(builder, &result, path, artifacts.file(identifier));
            } else {
                add(builder, &result, path ++ "/" ++ installed.BINARY_UNIT, artifacts.file(identifier));
                add(builder, &result, path ++ "/" ++ installed.MANIFEST_UNIT, artifacts.manifest(identifier) orelse @panic(messages.INVALID_RECIPE));
            }
        }
    }
    return result.items;
}

pub fn checks(builder: *std.Build, validator: *std.Build.Step.Compile, staged: std.Build.LazyPath) []const *std.Build.Step {
    var result: std.ArrayList(*std.Build.Step) = .empty;
    inline for (std.meta.fields(@TypeOf(declarations.BINARIES))) |field| {
        const definition = @field(declarations.BINARIES, field.name);
        if (comptime installedPath(definition)) |path| {
            if (definition.Destination == .Package) {
                const inspection = builder.addRunArtifact(validator);
                inspection.addArg(commands.INSPECT);
                inspection.addDirectoryArg(staged.path(builder, path));
                inspection.expectExitCode(0);
                const role = switch (definition.Destination.Package) {
                    .Binary => @tagName(BinaryType.Cli),
                    .Driver => @tagName(BinaryType.Driver),
                    .Service => @tagName(BinaryType.Service),
                };
                inspection.expectStdErrEqual(builder.fmt(commands.INSPECTED, .{
                    std.fs.path.basename(path), role, @tagName(definition.Profile),
                }));
                result.append(builder.allocator, &inspection.step) catch @panic(messages.OUT_OF_MEMORY);
            }
        }
    }
    return result.items;
}

fn installedPath(comptime definition: Definition) ?[]const u8 {
    return switch (definition.Destination) {
        .Core => |path| path,
        .Package => |kind| switch (kind) {
            .Driver => installed.SYSTEM_DRIVERS ++ "/" ++ definition.Name ++ installed.DRIVER_SUFFIX,
            .Service => installed.SYSTEM_SERVICES ++ "/" ++ definition.Name ++ installed.SERVICE_SUFFIX,
            .Binary => installed.SYSTEM_BINARIES ++ "/" ++ definition.Name ++ installed.BUNDLE_SUFFIX,
        },
    };
}

fn add(builder: *std.Build, outputs_list: *std.ArrayList(Output), path: []const u8, file: std.Build.LazyPath) void {
    outputs_list.append(builder.allocator, .{ .Path = path, .File = file }) catch @panic(messages.OUT_OF_MEMORY);
}

fn embed(source: *std.Build.Module, artifacts: *const Collection) void {
    source.addAnonymousImport(asset.WEAVER_IMPORT, .{ .root_source_file = artifacts.file(.Weaver) });
    source.addAnonymousImport(asset.AHCI_IMPORT, .{ .root_source_file = artifacts.file(.Ahci) });
    source.addAnonymousImport(asset.AFS_IMPORT, .{ .root_source_file = artifacts.file(.Afs) });
}
