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
const Interface = @import("sdk").device.types.contract.Interface;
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
    if (description.Type == .Driver) try validateDriver(description);
    return description;
}

pub fn rank(description: Descriptor, identity: Identity, version: u64) ?Priority {
    if (description.Type != .Driver or description.Provides.get(identity.Interface) != version) return null;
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
    if (equal(node.Name, schema.PROVIDES)) return provide(description, node);
    if (equal(node.Name, schema.MATCHES)) return match(description, node);
    return error.InvalidManifest;
}

fn provide(description: *Descriptor, node: Node) ManifestError!void {
    if (node.Arguments.len != 1) return error.InvalidManifest;
    for (node.Properties) |property| {
        if (!equal(property.Name, schema.PROTOCOL_VERSION)) return error.InvalidManifest;
    }
    const provider = catalog.parseInterface(try text(node.Arguments[0])) orelse return error.InvalidManifest;
    const version = try number(node, schema.PROTOCOL_VERSION);
    if (version == 0 or description.Provides.get(provider) != null) return error.InvalidManifest;
    description.Provides.set(provider, version);
}

fn match(description: *Descriptor, node: Node) ManifestError!void {
    if (node.Arguments.len != 2 or node.Properties.len != 0) return error.InvalidManifest;
    const kind = try text(node.Arguments[0]);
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

fn validateDriver(description: Descriptor) ManifestError!void {
    if (description.CompatibleCount == 0 and description.HardwareCount == 0) return error.InvalidManifest;
    for (std.meta.tags(Interface)) |interface| {
        if (description.Provides.get(interface) != null) return;
    }
    return error.InvalidManifest;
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
