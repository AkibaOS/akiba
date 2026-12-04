//! Read One Common Manifest Into Owned Typed Facts

const std = @import("std");

const bounds = @import("sdk").device.constants.selector;
const limits = @import("shared").bundle.constants.contract;
const names = @import("shared").bundle.manifest.names;
const schema = @import("shared").bundle.strings.schema;
const selector = @import("sdk").device.identity.selector;
const syntax = @import("shared").world.parse.syntax;
const values = @import("shared").world.parse.values;
const wire = @import("sdk").device.types.selector;

const Descriptor = @import("shared").bundle.types.manifest.descriptor.Descriptor;
const ManifestError = @import("shared").bundle.errors.manifest.schema.ManifestError;
const Node = @import("shared").world.types.parse.syntax.Node;
const Value = @import("shared").world.types.parse.syntax.Value;
const View = @import("sdk").device.types.contract.View;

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
    if (root == null or (description.Type == .Driver and description.SelectorCount == 0)) return error.InvalidManifest;
    return description;
}

pub fn rank(description: *const Descriptor, device: View) ?wire.Rank {
    if (description.Type != .Driver) return null;
    var strongest: ?wire.Rank = null;
    for (device.Facts, 0..) |*fact, position| {
        for (description.Selectors[0..description.SelectorCount]) |*key| {
            if (!selector.same(key, &fact.Key)) continue;
            const tier = std.enums.fromInt(wire.Tier, fact.Tier) orelse continue;
            const result: wire.Rank = .{ .Tier = tier, .Position = position };
            if (strongest == null or result.stronger(strongest.?)) strongest = result;
            break;
        }
    }
    return strongest;
}

fn header(node: Node) ManifestError!Descriptor {
    if (!equal(node.Name, schema.BUNDLE) or node.Arguments.len != 0) return error.InvalidManifest;
    for (node.Properties) |property| {
        if (!equal(property.Name, schema.ABI) and !equal(property.Name, schema.TYPE)) return error.InvalidManifest;
    }
    const value = values.property(node, schema.ABI) orelse return error.InvalidManifest;
    const abi = values.unsigned(value) catch return error.InvalidManifest;
    const kind = values.text(values.property(node, schema.TYPE) orelse return error.InvalidManifest) catch return error.InvalidManifest;
    if (abi != limits.ABI) return error.UnsupportedABI;
    return .{ .Type = names.bundleType(kind) orelse return error.UnsupportedType };
}

fn add(description: *Descriptor, node: Node) ManifestError!void {
    if (!equal(node.Name, schema.MATCHES) or node.Arguments.len != 0 or
        description.SelectorCount == description.Selectors.len) return error.InvalidManifest;
    var fields: [bounds.MAX_FIELDS]wire.Field = undefined;
    var count: usize = 0;
    var index = node.Properties.len;
    while (index != 0) {
        index -= 1;
        const property = node.Properties[index];
        for (fields[0..count]) |field| {
            if (equal(field.Name, property.Name)) break;
        } else {
            if (count == fields.len) return error.InvalidManifest;
            fields[count] = .{ .Name = property.Name, .Value = try propertyValue(property.Value) };
            count += 1;
        }
    }
    const key = selector.encode(fields[0..count]) orelse return error.InvalidManifest;
    for (description.Selectors[0..description.SelectorCount]) |*prior| {
        if (selector.same(prior, &key)) return error.InvalidManifest;
    }
    description.Selectors[description.SelectorCount] = key;
    description.SelectorCount += 1;
}

fn propertyValue(value: Value) ManifestError!wire.Value {
    if (value.Quoted) return .{ .Text = value.Text };
    if (values.boolean(value)) |flag| return .{ .Flag = flag } else |_| {}
    if (values.unsigned(value)) |number| return .{ .Unsigned = number } else |_| {}
    const text = values.text(value) catch return error.InvalidManifest;
    if (!selector.token(text)) return error.InvalidManifest;
    return .{ .Text = text };
}

fn equal(left: []const u8, right: []const u8) bool {
    return std.mem.eql(u8, left, right);
}
