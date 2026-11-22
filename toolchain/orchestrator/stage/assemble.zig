//! Assemble One Stage From Exact Graph Artifacts And Tracked Resources

const std = @import("std");

const labels = @import("../../staging/strings/command.zig");
const links = @import("../../staging/tree/links.zig");
const locations = @import("../../../shared/location/strings/installed/paths.zig");
const messages = @import("../strings/executable/messages.zig");
const paths = @import("../strings/paths.zig");
const scan = @import("../../staging/tree/scan.zig");
const steps = @import("../strings/steps/descriptions.zig");

const Assembly = @import("../types/stage/assembly.zig").Assembly;
const Collection = @import("../types/resource.zig").Collection;
const Output = @import("../types/executable/artifacts.zig").Output;
const Resource = @import("../types/resource.zig").Resource;

pub fn create(builder: *std.Build, host: *std.Build.Step.Compile, outputs: []const Output, skip: ?[]const u8, reserve_user: bool) std.Build.LazyPath {
    var resources = collect(builder, skip) catch @panic(messages.INVALID_RESOURCE);
    if (reserve_user) resources.append(builder.allocator, .{ .Path = locations.BINARIES, .File = null }) catch @panic(messages.OUT_OF_MEMORY);
    for (outputs) |entry| resources.append(builder.allocator, .{ .Path = entry.Path, .File = entry.File }) catch @panic(messages.OUT_OF_MEMORY);
    const assembly = builder.allocator.create(Assembly) catch @panic(messages.OUT_OF_MEMORY);
    assembly.* = .{
        .Step = std.Build.Step.init(.{ .id = .custom, .name = steps.STAGE_ASSEMBLY, .owner = builder, .makeFn = make }),
        .Inputs = resources.items,
        .Tool = host.getEmittedBin(),
        .Output = undefined,
    };
    assembly.Output = .{ .step = &assembly.Step };
    assembly.Tool.addStepDependencies(&assembly.Step);
    for (assembly.Inputs) |entry| if (entry.File) |file| file.addStepDependencies(&assembly.Step);
    return .{ .generated = .{ .file = &assembly.Output } };
}

pub fn add(builder: *std.Build, entries: *std.ArrayList(Output), path: []const u8, file: std.Build.LazyPath) void {
    entries.append(builder.allocator, .{ .Path = path, .File = file }) catch @panic(messages.OUT_OF_MEMORY);
}

fn collect(builder: *std.Build, skip: ?[]const u8) !std.ArrayList(Resource) {
    var collection: Collection = .{ .Builder = builder, .Skip = skip };
    try scan.visit(builder.allocator, builder.pathFromRoot(paths.RESOURCES_ROOT), links.ordinary, &collection, resource);
    std.mem.sort(Resource, collection.Entries.items, {}, earlier);
    return collection.Entries;
}

fn resource(collection: *Collection, _: std.fs.Dir, entry: std.fs.Dir.Entry, path: []const u8) !void {
    if (collection.Skip) |skip| if (std.mem.eql(u8, skip, path)) return;
    const builder = collection.Builder;
    const name = try builder.allocator.dupe(u8, path);
    const file: ?std.Build.LazyPath = switch (entry.kind) {
        .directory => null,
        .file => builder.path(builder.pathJoin(&.{ paths.RESOURCES_ROOT, name })),
        else => return error.InvalidResource,
    };
    try collection.Entries.append(builder.allocator, .{ .Path = name, .File = file });
}

fn make(step: *std.Build.Step, options: std.Build.Step.MakeOptions) !void {
    const assembly: *Assembly = @fieldParentPtr("Step", step);
    const builder = step.owner;
    const tool = assembly.Tool.getPath2(builder, step);
    var cache = builder.graph.cache.obtain();
    defer cache.deinit();
    _ = try cache.addFile(tool, null);
    var plan: std.ArrayList(u8) = .empty;
    defer plan.deinit(options.gpa);
    for (assembly.Inputs) |entry| {
        try plan.appendSlice(options.gpa, entry.Path);
        try plan.append(options.gpa, 0);
        if (entry.File) |file| {
            const input = file.getPath2(builder, step);
            _ = try cache.addFile(input, null);
            try plan.appendSlice(options.gpa, input);
        }
        try plan.append(options.gpa, 0);
    }
    cache.hash.addBytes(plan.items);
    const hit = try step.cacheHitAndWatch(&cache);
    const digest = cache.final();
    const directory = builder.pathJoin(&.{ paths.CACHE_OBJECT_DIRECTORY, &digest });
    const output = try builder.cache_root.join(builder.allocator, &.{directory});
    assembly.Output.path = try builder.cache_root.join(builder.allocator, &.{ directory, labels.TREE });
    if (!hit) {
        try builder.cache_root.handle.makePath(directory);
        try execute(step, options, tool, output, plan.items);
        try step.writeManifestAndWatch(&cache);
    }
}

fn execute(step: *std.Build.Step, options: std.Build.Step.MakeOptions, tool: []const u8, output: []const u8, recipe: []const u8) !void {
    var process = std.process.Child.init(&.{ tool, labels.STAGE, output }, options.gpa);
    process.stdin_behavior = .Pipe;
    process.stdout_behavior = .Inherit;
    process.stderr_behavior = .Inherit;
    process.spawn() catch |failure| return step.fail(steps.STAGE_EXECUTION, .{@errorName(failure)});
    var reaped = false;
    errdefer if (!reaped) {
        _ = process.kill() catch {};
    };
    process.stdin.?.writeAll(recipe) catch |failure| return step.fail(steps.STAGE_INPUT, .{@errorName(failure)});
    process.stdin.?.close();
    process.stdin = null;
    const result = try process.wait();
    reaped = true;
    if (result != .Exited or result.Exited != 0) return step.fail(steps.STAGE_EXIT, .{result});
}

fn earlier(_: void, left: Resource, right: Resource) bool {
    return std.mem.lessThan(u8, left.Path, right.Path);
}
