//! Parse Typed Supervisor Rules Without Hardware Locations

const std = @import("std");

const defaults = @import("pulse").world.constants.defaults;
const graph = @import("pulse").world.policy.graph;
const location = @import("shared").location.installed.resolve;
const names = @import("shared").bundle.manifest.names;
const schema = @import("pulse").world.strings.schema;
const syntax = @import("shared").world.parse.syntax;
const values = @import("shared").world.parse.values;

const Interface = @import("shared").bundle.types.manifest.descriptor.Interface;
const Node = @import("shared").world.types.parse.syntax.Node;
const Rule = @import("pulse").world.types.parse.supervision.Rule;
const Value = @import("shared").world.types.parse.syntax.Value;
const World = @import("pulse").world.types.parse.supervision.World;
const WorldError = @import("pulse").world.errors.parse.document.WorldError;

pub fn parse(allocator: std.mem.Allocator, bytes: []const u8) WorldError!World {
    if (bytes.len > defaults.MAX_WORLD_BYTES) return error.InvalidWorld;
    var arena = std.heap.ArenaAllocator.init(allocator);
    errdefer arena.deinit();
    const owned = arena.allocator();
    const nodes = try syntax.parse(&arena, bytes);
    var rules: std.ArrayList(Rule) = .empty;
    var preferences = std.EnumArray(Interface, ?[]const u8).initFill(null);
    var index: usize = 0;
    while (index < nodes.len) {
        const root = index;
        const node = nodes[root];
        index += 1;
        while (index < nodes.len and nodes[index].Parent != null) : (index += 1) {}
        if (node.Disabled) continue;
        if (node.Arguments.len != 1) return error.InvalidWorld;
        const label = try identity(node.Arguments[0]);
        const children = nodes[root + 1 .. index];
        if (same(node.Name, schema.PREFER)) {
            const interface = names.interface(label) orelse return error.InvalidPreference;
            if (preferences.get(interface) != null) return error.DuplicatePreference;
            try keys(node, &.{schema.BINARY});
            if (hasChildren(children)) return error.InvalidWorld;
            preferences.set(interface, try binary(node));
            continue;
        }
        const provider = same(node.Name, schema.PROVIDER);
        if (!provider and !same(node.Name, schema.SERVICE)) return error.InvalidWorld;
        try rules.append(owned, try rule(owned, node, root, children, label, provider));
    }
    for (rules.items) |*entry| {
        if (entry.Role == .Provider) {
            const interface = entry.Role.Provider;
            entry.Preferred = preferences.get(interface);
            preferences.set(interface, null);
        }
    }
    for (preferences.values) |choice| if (choice != null) return error.InvalidPreference;
    const ordered = try graph.order(owned, rules.items);
    return .{ .Arena = arena, .Rules = rules.items, .Order = ordered };
}

fn rule(allocator: std.mem.Allocator, node: Node, root: usize, children: []const Node, label: []const u8, provider: bool) WorldError!Rule {
    try keys(node, if (provider)
        &.{ schema.ENABLED, schema.REQUIRED, schema.RESTART, schema.TIMEOUT }
    else
        &.{ schema.BINARY, schema.ENABLED, schema.REQUIRED, schema.RESTART, schema.TIMEOUT, schema.CONTROL });
    var result: Rule = .{
        .Name = label,
        .Role = if (provider) .{ .Provider = names.interface(label) orelse return error.InvalidWorld } else .{ .Service = try binary(node) },
        .Enabled = try flag(node, schema.ENABLED, true),
        .Required = try flag(node, schema.REQUIRED, true),
        .Controller = try flag(node, schema.CONTROL, false),
        .Restarts = try number(node, schema.RESTART, 0),
        .Timeout = try number(node, schema.TIMEOUT, defaults.TIMEOUT_TICKS),
    };
    if (result.Timeout == 0) return error.InvalidWorld;
    var after: std.ArrayList([]const u8) = .empty;
    var got_params = false;
    for (children) |child| {
        if (child.Disabled) continue;
        if (provider or child.Parent != root or child.Properties.len != 0) return error.InvalidWorld;
        if (same(child.Name, schema.AFTER) and child.Arguments.len > 0) {
            for (child.Arguments) |argument| try after.append(allocator, try identity(argument));
        } else if (same(child.Name, schema.PARAMETERS) and child.Arguments.len == 1 and !got_params) {
            result.Parameters = try values.text(child.Arguments[0]);
            got_params = true;
        } else return error.InvalidWorld;
    }
    result.After = after.items;
    return result;
}

fn keys(node: Node, accepted: []const []const u8) WorldError!void {
    for (node.Properties) |property| {
        for (accepted) |key| {
            if (same(key, property.Name)) break;
        } else return error.InvalidWorld;
    }
}

fn identity(value: Value) WorldError![]const u8 {
    const text = try values.text(value);
    return if (location.validIdentity(text)) text else error.InvalidWorld;
}

fn binary(node: Node) WorldError![]const u8 {
    return identity(values.property(node, schema.BINARY) orelse return error.InvalidWorld);
}

fn flag(node: Node, key: []const u8, fallback: bool) WorldError!bool {
    return if (values.property(node, key)) |value| values.boolean(value) else fallback;
}

fn number(node: Node, key: []const u8, fallback: u64) WorldError!u64 {
    return if (values.property(node, key)) |value| values.unsigned(value) else fallback;
}

fn hasChildren(nodes: []const Node) bool {
    for (nodes) |node| if (!node.Disabled) return true;
    return false;
}

fn same(left: []const u8, right: []const u8) bool {
    return std.mem.eql(u8, left, right);
}
