//! Read One Common Manifest Into Owned Typed Facts

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const hardware = @import("sdk").device.identity.hardware;
const limits = @import("shared").bundle.constants.contract;
const names = @import("shared").bundle.manifest.names;
const schema = @import("shared").bundle.strings.schema;
const syntax = @import("shared").world.parse.syntax;
const values = @import("shared").world.parse.values;

const Descriptor = @import("shared").bundle.types.manifest.descriptor.Descriptor;
const Identity = @import("sdk").device.types.contract.Identity;
const ManifestError = @import("shared").bundle.errors.manifest.schema.ManifestError;
const Node = @import("shared").world.types.parse.syntax.Node;
const Priority = @import("shared").bundle.types.manifest.descriptor.Priority;
const Value = @import("shared").world.types.parse.syntax.Value;

pub fn parse(allocator: std.mem.Allocator, bytes: []const u8) ManifestError!Descriptor {
    if (bytes.len > limits.MAX_MANIFEST_BYTES) return error.TooLarge;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const nodes = syntax.parse(&arena, bytes) catch |failure| switch (failure) {
        error.OutOfMemory => return error.OutOfMemory,
        error.InvalidWorld => return error.InvalidManifest,
    };
    var root: ?usize = null;
    var description: Descriptor = undefined;
    for (nodes, 0..) |node, index| {
        if (node.Disabled) continue;
        if (node.Parent) |parent| {
            if (root != parent or description.Type != .Driver) return error.InvalidManifest;
            try add(&description, node);
        } else {
            if (root != null) return error.InvalidManifest;
            description = try header(node);
            root = index;
        }
    }
    if (root == null) return error.InvalidManifest;
    if (description.Type == .Driver and description.Platform == null and
        description.CompatibleCount == 0 and description.HardwareCount == 0) return error.InvalidManifest;
    return description;
}

pub fn rank(description: Descriptor, identity: Identity) ?Priority {
    if (description.Type != .Driver) return null;
    if (identity.Platform) |discovered| {
        const target = description.Platform orelse return null;
        return if (std.meta.eql(target, discovered)) .Compatible else null;
    }
    if (identity.Hardware) |measured| {
        for (description.Hardware[0..description.HardwareCount]) |id| {
            if (std.meta.eql(id, measured)) return .Hardware;
        }
    }
    for (description.Compatible[0..description.CompatibleCount]) |id| {
        if (std.mem.eql(u8, &id, &identity.Compatible)) return .Compatible;
    }
    return null;
}

fn header(node: Node) ManifestError!Descriptor {
    if (!equal(node.Name, schema.BUNDLE) or node.Arguments.len != 0) return error.InvalidManifest;
    for (node.Properties) |property| {
        if (!equal(property.Name, schema.ABI) and !equal(property.Name, schema.TYPE)) return error.InvalidManifest;
    }
    const abi = try number(node, schema.ABI);
    const kind = try text(values.property(node, schema.TYPE) orelse return error.InvalidManifest);
    if (abi != limits.ABI) return error.UnsupportedABI;
    return .{ .Type = names.bundleType(kind) orelse return error.UnsupportedType };
}

fn add(description: *Descriptor, node: Node) ManifestError!void {
    if (!equal(node.Name, schema.MATCHES) or node.Arguments.len == 0) return error.InvalidManifest;
    const kind = try text(node.Arguments[0]);
    if (equal(kind, schema.I8042)) {
        if (description.Platform != null or node.Arguments.len != 1) return error.InvalidManifest;
        for (node.Properties) |property| if (!equal(property.Name, schema.PORT)) return error.InvalidManifest;
        const port = try number(node, schema.PORT);
        if (port != 1) return error.InvalidManifest;
        description.Platform = .{ .I8042Keyboard = @intCast(port) };
    } else if (equal(kind, schema.UEFI)) {
        if (description.Platform != null or node.Arguments.len != 2 or node.Properties.len != 0 or
            !equal(try text(node.Arguments[1]), schema.GOP)) return error.InvalidManifest;
        description.Platform = .UefiGopLinear;
    } else try match(description, node, kind);
}

fn match(description: *Descriptor, node: Node, kind: []const u8) ManifestError!void {
    if (node.Arguments.len != 2 or node.Properties.len != 0) return error.InvalidManifest;
    const name = try text(node.Arguments[1]);
    if (equal(kind, schema.HARDWARE)) {
        const id = hardware.parse(name) orelse return error.InvalidManifest;
        if (description.HardwareCount == description.Hardware.len) return error.InvalidManifest;
        for (description.Hardware[0..description.HardwareCount]) |previous| {
            if (std.meta.eql(previous, id)) return error.InvalidManifest;
        }
        description.Hardware[description.HardwareCount] = id;
        description.HardwareCount += 1;
    } else if (equal(kind, schema.COMPATIBLE)) {
        const id = catalog.compatible(name) orelse return error.InvalidManifest;
        if (description.CompatibleCount == description.Compatible.len) return error.InvalidManifest;
        for (description.Compatible[0..description.CompatibleCount]) |previous| {
            if (std.mem.eql(u8, &previous, &id)) return error.InvalidManifest;
        }
        description.Compatible[description.CompatibleCount] = id;
        description.CompatibleCount += 1;
    } else return error.InvalidManifest;
}

fn number(node: Node, key: []const u8) ManifestError!u64 {
    return values.unsigned(values.property(node, key) orelse return error.InvalidManifest) catch error.InvalidManifest;
}

fn text(value: Value) ManifestError![]const u8 {
    return values.text(value) catch error.InvalidManifest;
}

fn equal(left: []const u8, right: []const u8) bool {
    return std.mem.eql(u8, left, right);
}
