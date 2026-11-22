//! Emit The Common World Shape From The Build Declaration

const std = @import("std");

const contract = @import("../../../shared/bundle/constants/contract.zig");
const installed = @import("../../../shared/location/strings/installed/paths.zig");
const layout = @import("../../../sdk/entry/constants/record/layout.zig");
const messages = @import("../strings/executable/messages.zig");
const schema = @import("../../../shared/bundle/strings/schema.zig");

const Definition = @import("../types/executable/definition.zig").Definition;

pub fn add(builder: *std.Build, output: *std.Build.Step.WriteFile, definition: Definition) ?std.Build.LazyPath {
    const kind = switch (definition.Recipe.Target) {
        .Init => return null,
        .Binary => |value| value,
    };
    const header = builder.fmt(schema.ROOT_FORMAT, .{ contract.VERSION, layout.VERSION, schema.CLASSES[@intFromEnum(kind)] });
    const provided: []const u8 = if (definition.Provides) |item|
        builder.fmt(schema.PROVIDES_FORMAT, .{ schema.INTERFACES[@intFromEnum(item.Interface)], item.Version })
    else
        &.{};
    const matched: []const u8 = if (definition.Matches) |hardware|
        builder.fmt(schema.MATCHES_FORMAT, .{schema.HARDWARE[@intFromEnum(hardware)]})
    else
        &.{};
    const content = if (provided.len == 0 and matched.len == 0)
        builder.fmt(schema.EMPTY_FORMAT, .{header})
    else
        builder.fmt(schema.CHILDREN_FORMAT, .{ header, provided, matched });
    return output.add(builder.fmt(messages.MANIFEST_PATH, .{ definition.Name, installed.MANIFEST_UNIT }), content);
}
