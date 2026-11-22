//! Validate Work In An Owned Directory Before Publishing A Bundle

const std = @import("std");

const backend = @import("mkbinary").compile.backend;
const bundle = @import("shared").bundle;
const identities = @import("shared").location.constants.installed.identity;
const labels = @import("mkbinary").strings.command;
const location = @import("shared").location.installed.resolve;
const paths = @import("shared").location.strings.installed.paths;
const verify = @import("mkbinary").package.verify;
const workspace = @import("mkbinary").constants.workspace;

const Descriptor = bundle.types.manifest.descriptor.Descriptor;
const Kind = @import("shared").location.types.installed.location.Kind;
const Recipe = bundle.types.manifest.recipe.Recipe;
const Request = @import("mkbinary").types.request.Request;

pub fn publish(allocator: std.mem.Allocator, request: Request) !void {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const owned = arena.allocator();
    const text = try std.fs.cwd().readFileAlloc(owned, request.Manifest, bundle.constants.contract.MAX_MANIFEST_BYTES);
    const description = try bundle.manifest.read.parse(owned, text);
    const recipe: Recipe = .{ .Target = .{ .Binary = description.Type } };
    try recipe.validate();
    const kind: Kind = if (description.Type == .Driver) .Driver else .Binary;
    var spelling: [identities.MAX_BYTES + @max(paths.BUNDLE_SUFFIX.len, paths.DRIVER_SUFFIX.len)]u8 = undefined;
    const name = try location.bundleName(&spelling, request.Identity, kind);
    const root = try std.fs.cwd().realpathAlloc(owned, request.Destination);
    var parent = try std.fs.cwd().openDir(root, .{ .no_follow = true });
    defer parent.close();
    const published = try std.fs.path.join(owned, &.{ root, name });
    try available(parent, name);
    const temporary = try reserve(owned, parent);
    errdefer parent.deleteTree(temporary) catch |failure| std.debug.print(labels.CLEANUP_FAILED, .{@errorName(failure)});
    try write(owned, parent, root, temporary, name, text, description, request);
    std.debug.print(labels.PUBLISHED, .{published});
}

fn write(allocator: std.mem.Allocator, parent: std.fs.Dir, root: []const u8, temporary: []const u8, name: []const u8, text: []const u8, description: Descriptor, request: Request) !void {
    const image = switch (request.Input) {
        .Source => |source| built: {
            const relative = try std.fs.path.join(allocator, &.{ temporary, labels.WORK });
            try parent.makeDir(relative);
            const work = try std.fs.path.join(allocator, &.{ root, relative });
            const output = try backend.build(allocator, source, work);
            const bytes = try verify.readImage(allocator, std.fs.cwd(), output);
            try parent.deleteTree(relative);
            break :built bytes;
        },
        .Linked => |path| try verify.readImage(allocator, std.fs.cwd(), path),
    };
    const profile = try verify.native(allocator, description, image);
    if (request.Input == .Source and profile != .Dynamic) return error.IncompatibleProfile;
    {
        var members = try parent.openDir(temporary, .{ .no_follow = true });
        defer members.close();
        try members.writeFile(.{ .sub_path = paths.MANIFEST_UNIT, .data = text, .flags = .{ .exclusive = true } });
        try members.writeFile(.{ .sub_path = paths.BINARY_UNIT, .data = image, .flags = .{ .exclusive = true } });
    }
    try available(parent, name);
    try parent.rename(temporary, name);
}

fn reserve(allocator: std.mem.Allocator, parent: std.fs.Dir) ![]const u8 {
    for (0..workspace.TEMPORARY_ATTEMPTS) |_| {
        const name = try std.fmt.allocPrint(allocator, labels.TEMP_FORMAT, .{std.crypto.random.int(u64)});
        parent.makeDir(name) catch |failure| switch (failure) {
            error.PathAlreadyExists => continue,
            else => return failure,
        };
        return name;
    }
    return error.TemporaryCollision;
}

fn available(parent: std.fs.Dir, name: []const u8) !void {
    parent.access(name, .{}) catch |failure| switch (failure) {
        error.FileNotFound => return,
        else => return failure,
    };
    return error.DestinationExists;
}
