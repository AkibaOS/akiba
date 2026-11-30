//! Build A Complete Stage In A Fresh Owned Directory

const std = @import("std");

const activate = @import("staging").tree.activate;
const bounds = @import("staging").constants.bounds;
const labels = @import("staging").strings.command;
const links = @import("staging").tree.links;
const plan = @import("staging").tree.plan;
const scan = @import("staging").tree.scan;

pub fn stage(allocator: std.mem.Allocator, output: []const u8, arguments: []const []const u8) !void {
    try plan.check(allocator, arguments);
    try links.ordinary(output);
    var parent = try std.fs.cwd().openDir(output, .{ .no_follow = true });
    defer parent.close();
    const temporary = try reserve(allocator, parent);
    defer allocator.free(temporary);
    errdefer remove(parent, temporary);
    {
        var destination_tree = try parent.openDir(temporary, .{ .no_follow = true });
        defer destination_tree.close();
        var index: usize = 0;
        while (index < arguments.len) : (index += 2) {
            const destination = arguments[index];
            const input = arguments[index + 1];
            if (input.len == 0) {
                try destination_tree.makePath(destination);
            } else {
                try links.ordinary(input);
                if ((try std.fs.cwd().statFile(input)).kind != .file) return error.InvalidStageSource;
                if (std.fs.path.dirname(destination)) |folder| try destination_tree.makePath(folder);
                try std.fs.cwd().copyFile(input, destination_tree, destination, .{});
            }
        }
    }
    try activate.move(parent, temporary, labels.TREE, labels.STAGE_ACTIVATION);
}

pub fn tree(allocator: std.mem.Allocator, source_path: []const u8, destination: std.fs.Dir) !void {
    try scan.visit(allocator, source_path, links.ordinary, destination, member);
}

fn member(destination: std.fs.Dir, source: std.fs.Dir, entry: std.fs.Dir.Entry, relative: []const u8) !void {
    if (!plan.validPath(relative)) return error.InvalidStagePath;
    switch (entry.kind) {
        .directory => try destination.makeDir(relative),
        .file => try source.copyFile(entry.name, destination, relative, .{}),
        else => return error.InvalidStageSource,
    }
}

pub fn reserve(allocator: std.mem.Allocator, parent: std.fs.Dir) ![]u8 {
    for (0..bounds.TEMPORARY_ATTEMPTS) |_| {
        const candidate = try std.fmt.allocPrint(allocator, labels.TEMPORARY_FORMAT, .{std.crypto.random.int(u64)});
        parent.makeDir(candidate) catch |failure| {
            allocator.free(candidate);
            if (failure == error.PathAlreadyExists) continue;
            return failure;
        };
        return candidate;
    }
    return error.TemporaryCollision;
}

pub fn remove(parent: std.fs.Dir, temporary: []const u8) void {
    parent.deleteTree(temporary) catch |failure| std.debug.print(labels.CLEANUP_FAILED, .{ temporary, @errorName(failure) });
}
