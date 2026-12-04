//! Validate Discovered Selectors And Resolve Provider Protocol Names

const std = @import("std");

const block = @import("sdk").storage.constants.postman;
const display = @import("sdk").display.constants.postman;
const keyboard = @import("sdk").keyboard.constants.postman;
const names = @import("sdk").device.constants.contract;
const selector = @import("sdk").device.identity.selector;
const match = @import("sdk").device.types.selector;
const types = @import("sdk").device.types.contract;

pub fn protocol(interface: types.Interface) types.Protocol {
    return switch (interface) {
        .Keyboard => .{ .Name = names.KEYBOARD, .Version = keyboard.VERSION },
        .Display => .{ .Name = names.DISPLAY, .Version = display.VERSION },
        .Block => .{ .Name = names.BLOCK, .Version = block.VERSION },
    };
}

pub fn parseInterface(text: []const u8) ?types.Interface {
    for (std.meta.tags(types.Interface)) |tag| {
        if (std.mem.eql(u8, text, protocol(tag).Name)) return tag;
    }
    return null;
}

pub fn identity(interface: types.Interface, facts: []const match.Fact) ?types.Identity {
    var result: types.Identity = .{ .Interface = @intFromEnum(interface) };
    if (facts.len > result.Facts.len) return null;
    result.Count = facts.len;
    @memcpy(result.Facts[0..facts.len], facts);
    return if (inspect(&result) != null) result else null;
}

pub fn inspect(record: *const types.Identity) ?types.View {
    const interface = std.enums.fromInt(types.Interface, record.Interface) orelse return null;
    if (record.Count == 0 or record.Count > record.Facts.len) return null;
    const facts = record.Facts[0..@intCast(record.Count)];
    for (facts, 0..) |*fact, index| {
        if (std.enums.fromInt(match.Tier, fact.Tier) == null or !selector.valid(&fact.Key)) return null;
        for (facts[0..index]) |*prior| if (selector.same(&prior.Key, &fact.Key)) return null;
    }
    return .{ .Interface = interface, .Facts = facts };
}

pub fn rank(view: types.View, key: *const match.Selector) ?match.Rank {
    for (view.Facts, 0..) |*fact, position| {
        if (!selector.same(&fact.Key, key)) continue;
        return .{ .Tier = std.enums.fromInt(match.Tier, fact.Tier) orelse return null, .Position = position };
    }
    return null;
}
