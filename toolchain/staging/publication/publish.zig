//! Activate A Complete Disk And Source Generation Together

const std = @import("std");

const activate = @import("staging").tree.activate;
const compare = @import("staging").tree.compare;
const copy = @import("staging").tree.copy;
const labels = @import("staging").strings.command;
const links = @import("staging").tree.links;

const Target = @import("staging").types.publication.target.Target;

pub fn disk(allocator: std.mem.Allocator, source: []const u8, image: []const u8, destination: []const u8) !void {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const owned = arena.allocator();
    const cwd = std.fs.cwd();
    const name = std.fs.path.basename(destination);
    if (name.len == 0 or std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..")) return error.InvalidPublicationTarget;
    const folder = std.fs.path.dirname(destination) orelse ".";
    try ordinary(folder);
    try ordinary(destination);
    try links.ordinary(image);
    if ((try cwd.statFile(image)).kind != .file) return error.InvalidStageSource;
    var parent = try cwd.openDir(folder, .{ .no_follow = true });
    defer parent.close();
    const storage = try std.fmt.allocPrint(owned, labels.GENERATIONS_FORMAT, .{name});
    const storage_path = try std.fs.path.join(owned, &.{ folder, storage });
    try ordinary(storage_path);
    parent.makeDir(storage) catch |failure| if (failure != error.PathAlreadyExists) return failure;
    var generations = try parent.openDir(storage, .{ .no_follow = true });
    defer generations.close();
    try ordinary(try std.fs.path.join(owned, &.{ storage_path, labels.PUBLICATION_LOCK }));
    var lock = generations.createFile(labels.PUBLICATION_LOCK, .{ .read = true, .truncate = false, .lock = .exclusive, .lock_nonblocking = true }) catch |failure| {
        if (failure == error.WouldBlock or failure == error.FileBusy) return error.PublicationBusy;
        std.debug.print(labels.LOCK_FAILED, .{ destination, @errorName(failure) });
        return failure;
    };
    defer lock.close();
    const old = try current(owned, destination);
    const published = try std.fs.path.join(owned, &.{ destination, labels.STABLE_IMAGE });
    const staged = try std.fs.path.join(owned, &.{ destination, labels.STABLE_TREE });
    if (old.Image and old.Tree and try compare.files(image, published) and try compare.trees(owned, source, staged)) {
        std.debug.print(labels.UNCHANGED, .{published});
        return;
    }
    const scratch = try copy.reserve(owned, generations);
    var retained = false;
    defer if (!retained) copy.remove(generations, scratch);
    prepare(owned, generations, scratch, source, image) catch |failure| {
        std.debug.print(labels.PREPARE_FAILED, .{ destination, @errorName(failure) });
        return failure;
    };
    if (!std.meta.eql(old, try current(owned, destination))) return error.PublicationChanged;
    const previous = try std.fs.path.join(owned, &.{ storage, scratch, labels.PREVIOUS });
    const candidate = try std.fs.path.join(owned, &.{ storage, scratch, labels.TREE });
    const saved = try std.fs.path.join(owned, &.{ folder, previous });
    errdefer if (retained) {
        if (activate.move(parent, previous, name, labels.RESTORE_GENERATION)) |_| {
            retained = false;
        } else |_| {
            std.debug.print(labels.ROLLBACK_FAILED, .{saved});
        }
    };
    if (old.Exists) {
        try activate.move(parent, name, previous, labels.ARCHIVE_GENERATION);
        retained = true;
    }
    try activate.move(parent, candidate, name, labels.ACTIVATE_GENERATION);
    if (retained) std.debug.print(labels.PRESERVED, .{saved});
    std.debug.print(labels.PUBLISHED, .{published});
}

fn prepare(allocator: std.mem.Allocator, generations: std.fs.Dir, scratch: []const u8, source: []const u8, image: []const u8) !void {
    const tree = try std.fs.path.join(allocator, &.{ scratch, labels.TREE, labels.STABLE_TREE });
    const staged_image = try std.fs.path.join(allocator, &.{ scratch, labels.TREE, labels.STABLE_IMAGE });
    try generations.makePath(tree);
    var output = try generations.openDir(tree, .{ .no_follow = true });
    defer output.close();
    try copy.tree(allocator, source, output);
    try std.fs.cwd().copyFile(image, generations, staged_image, .{});
}

fn current(allocator: std.mem.Allocator, destination: []const u8) !Target {
    try ordinary(destination);
    var directory = std.fs.cwd().openDir(destination, .{ .iterate = true, .no_follow = true }) catch |failure| switch (failure) {
        error.FileNotFound => return .{},
        else => return failure,
    };
    defer directory.close();
    var result: Target = .{ .Exists = true };
    var entries = directory.iterate();
    while (try entries.next()) |entry| {
        if (std.mem.eql(u8, entry.name, labels.STABLE_TREE) and entry.kind == .directory) {
            result.Tree = true;
        } else if (std.mem.eql(u8, entry.name, labels.STABLE_IMAGE) and entry.kind == .file) {
            result.Image = true;
        } else if (entry.kind != .directory or !legacyArchive(entry.name)) return error.InvalidPublicationTarget;
        const path = try std.fs.path.join(allocator, &.{ destination, entry.name });
        defer allocator.free(path);
        try ordinary(path);
    }
    return result;
}

fn legacyArchive(name: []const u8) bool {
    if (std.mem.startsWith(u8, name, labels.TEMPORARY_PREFIX)) {
        _ = std.fmt.parseInt(u64, name[labels.TEMPORARY_PREFIX.len..], 16) catch return false;
        return true;
    }
    return name.len > labels.LEGACY_HISTORY_PREFIX.len and std.mem.startsWith(u8, name, labels.LEGACY_HISTORY_PREFIX);
}

fn ordinary(path: []const u8) !void {
    links.ordinary(path) catch |failure| return if (failure == error.UnsafeLink) error.InvalidPublicationTarget else failure;
}
