//! Apply The Shared ELF And Bundle Checks Before Publication

const std = @import("std");

const address = @import("common").constants.memory.layout;
const bundle = @import("shared").bundle;
const elf = @import("shared").elf;
const identities = @import("shared").location.constants.installed.identity;
const labels = @import("mkbinary").strings.command;
const location = @import("shared").location.installed.resolve;
const paths = @import("shared").location.strings.installed.paths;
const ranges = @import("shared").launch.reserve.ranges;
const sizes = @import("common").constants.memory.sizes;

const Descriptor = bundle.types.manifest.descriptor.Descriptor;
const Kind = @import("shared").location.types.installed.location.Kind;
const Policy = elf.types.image.Policy;
const Profile = bundle.types.manifest.recipe.Profile;
const Recipe = bundle.types.manifest.recipe.Recipe;

pub fn native(allocator: std.mem.Allocator, descriptor: Descriptor, bytes: []const u8) !Profile {
    try elf.read.executable.check(bytes);
    if (descriptor.Type == .Driver and bundle.manifest.driver.declaration(descriptor, bytes) == null) return error.InvalidDriverNote;
    const header = try elf.read.header.read(bytes);
    const profile: Profile = if (header.isExecutable()) .Fixed else .Dynamic;
    const recipe: Recipe = .{ .Target = .{ .Binary = descriptor.Type }, .Profile = profile };
    try recipe.validate();
    const policy: Policy = .{
        .MinimumAddress = sizes.PAGE_SIZE,
        .MaximumAddress = address.USER_SPACE_END,
        .MaximumPages = address.USER_SPACE_END / sizes.PAGE_SIZE,
    };
    if (profile == .Fixed) {
        var image = try elf.validate.image.parse(allocator, bytes, policy);
        defer image.deinit();
        try ranges.requireOrdinary(&image);
    } else {
        const shape = try elf.validate.load.shape(try elf.read.programs.read(bytes, header));
        const bias = shape.alignedBias(policy.MinimumAddress -| shape.Start) orelse return error.InvalidSegment;
        var layout = try elf.validate.dynamic.parse(allocator, bytes, bias, .Executable, policy);
        layout.Image.deinit();
    }
    return profile;
}

pub fn inspect(allocator: std.mem.Allocator, directory: []const u8) !void {
    var root = try std.fs.cwd().openDir(directory, .{ .no_follow = true, .iterate = true });
    defer root.close();
    try directMembers(root);
    const manifest = try root.readFileAlloc(allocator, paths.MANIFEST_UNIT, bundle.constants.contract.MAX_MANIFEST_BYTES);
    defer allocator.free(manifest);
    const descriptor = try bundle.manifest.read.parse(allocator, manifest);
    const kind: Kind = location.bundleKind(descriptor.Type);
    const suffix = location.suffix(kind);
    const name = std.fs.path.basename(directory);
    if (!std.mem.endsWith(u8, name, suffix)) return error.TypeMismatch;
    var expected: [identities.MAX_BUNDLE_NAME_BYTES]u8 = undefined;
    if (!std.mem.eql(u8, name, try location.bundleName(&expected, name[0 .. name.len - suffix.len], kind))) return error.InvalidIdentity;
    const image = try readImage(allocator, root, paths.BINARY_UNIT);
    defer allocator.free(image);
    const profile = try native(allocator, descriptor, image);
    std.debug.print(labels.INSPECTED, .{ name, @tagName(descriptor.Type), @tagName(profile) });
}

fn directMembers(directory: std.fs.Dir) !void {
    var iterator = directory.iterate();
    var manifest = false;
    var binary = false;
    while (try iterator.next()) |entry| {
        if (std.mem.eql(u8, entry.name, paths.MANIFEST_UNIT)) {
            if (entry.kind != .file) return error.InvalidBundleMember;
            manifest = true;
        } else if (std.mem.eql(u8, entry.name, paths.BINARY_UNIT)) {
            if (entry.kind != .file) return error.InvalidBundleMember;
            binary = true;
        }
    }
    if (!manifest) return error.MissingManifest;
    if (!binary) return error.MissingBinary;
}

pub fn readImage(allocator: std.mem.Allocator, directory: std.fs.Dir, path: []const u8) ![]u8 {
    var file = try directory.openFile(path, .{});
    defer file.close();
    const info = try file.stat();
    if (info.kind != .file) return error.InvalidExecutable;
    const size = std.math.cast(usize, info.size) orelse return error.ImageTooLarge;
    if (size > bundle.constants.contract.MAX_EXECUTABLE_BYTES) return error.ImageTooLarge;
    return file.readToEndAlloc(allocator, size);
}
