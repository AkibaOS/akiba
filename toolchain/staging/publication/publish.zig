//! Publish The Completed Image Without Losing Its Prior Working Stage

const std = @import("std");

const copy = @import("staging").tree.copy;
const labels = @import("staging").strings.command;
const links = @import("staging").tree.links;

pub fn disk(allocator: std.mem.Allocator, source: []const u8, image: []const u8, destination: []const u8) !void {
    const cwd = std.fs.cwd();
    try ordinary(destination);
    try links.ordinary(image);
    cwd.makeDir(destination) catch |failure| if (failure != error.PathAlreadyExists) return failure;
    var parent = try cwd.openDir(destination, .{ .iterate = true, .no_follow = true });
    defer parent.close();
    parent.makeDir(labels.PUBLICATION_LOCK) catch |failure| {
        if (failure == error.PathAlreadyExists) return error.PublicationBusy;
        return failure;
    };
    defer parent.deleteDir(labels.PUBLICATION_LOCK) catch |failure| std.debug.print(labels.CLEANUP_FAILED, .{ labels.PUBLICATION_LOCK, @errorName(failure) });
    const old = try present(allocator, parent, destination, labels.STABLE_TREE, .directory);
    _ = try present(allocator, parent, destination, labels.STABLE_IMAGE, .file);
    const scratch = try copy.reserve(allocator, parent);
    defer allocator.free(scratch);
    var retained = false;
    defer if (!retained) copy.remove(parent, scratch);
    const previous = try std.fs.path.join(allocator, &.{ scratch, labels.PREVIOUS });
    defer allocator.free(previous);
    const candidate = try std.fs.path.join(allocator, &.{ scratch, labels.TREE });
    defer allocator.free(candidate);
    const pending_image = try std.fs.path.join(allocator, &.{ scratch, labels.STABLE_IMAGE });
    defer allocator.free(pending_image);
    const saved = try std.fs.path.join(allocator, &.{ destination, previous });
    defer allocator.free(saved);
    const published = try std.fs.path.join(allocator, &.{ destination, labels.STABLE_IMAGE });
    defer allocator.free(published);
    {
        try parent.makeDir(candidate);
        var next = try parent.openDir(candidate, .{ .no_follow = true });
        defer next.close();
        try copy.tree(allocator, source, next);
        if ((try cwd.statFile(image)).kind != .file) return error.InvalidStageSource;
        try cwd.copyFile(image, parent, pending_image, .{});
    }
    if ((try present(allocator, parent, destination, labels.STABLE_TREE, .directory)) != old) return error.PublicationChanged;
    _ = try present(allocator, parent, destination, labels.STABLE_IMAGE, .file);
    var archived = false;
    var moved = false;
    errdefer {
        if (moved) parent.rename(labels.STABLE_TREE, candidate) catch {
            retained = true;
        };
        if (archived) parent.rename(previous, labels.STABLE_TREE) catch {
            retained = true;
            std.debug.print(labels.ROLLBACK_FAILED, .{saved});
        };
    }
    if (old) {
        try parent.rename(labels.STABLE_TREE, previous);
        archived = true;
    }
    try parent.rename(candidate, labels.STABLE_TREE);
    moved = true;
    try parent.rename(pending_image, labels.STABLE_IMAGE);
    if (archived) {
        retained = true;
        std.debug.print(labels.PRESERVED, .{saved});
    }
    std.debug.print(labels.PUBLISHED, .{published});
}

fn present(allocator: std.mem.Allocator, parent: std.fs.Dir, directory: []const u8, name: []const u8, kind: std.fs.File.Kind) !bool {
    var it = parent.iterate();
    while (try it.next()) |entry| {
        if (!std.ascii.eqlIgnoreCase(entry.name, name)) continue;
        if (!std.mem.eql(u8, name, entry.name) or entry.kind != kind) return error.InvalidPublicationTarget;
        const path = try std.fs.path.join(allocator, &.{ directory, entry.name });
        defer allocator.free(path);
        try ordinary(path);
        return true;
    }
    return false;
}

fn ordinary(path: []const u8) !void {
    links.ordinary(path) catch |failure| return if (failure == error.UnsafeLink) error.InvalidPublicationTarget else failure;
}
