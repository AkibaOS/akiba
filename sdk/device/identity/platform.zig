//! Canonical Selectors For Verified Platform Resources

const catalog = @import("sdk").device.identity.catalog;
const names = @import("sdk").device.strings.selector;
const selector = @import("sdk").device.identity.selector;

const Identity = @import("sdk").device.types.contract.Identity;
const Interface = @import("sdk").device.types.contract.Interface;
const Selector = @import("sdk").device.types.selector.Selector;
const Tier = @import("sdk").device.types.selector.Tier;

pub fn keyboard(port: u8) Identity {
    const key = selector.encode(&.{
        .{ .Name = names.SOURCE, .Value = .{ .Text = names.I8042 } },
        .{ .Name = names.PORT, .Value = .{ .Unsigned = port } },
        .{ .Name = names.KIND, .Value = .{ .Text = names.KEYBOARD } },
    }).?;
    return catalog.identity(.Keyboard, &.{.{ .Tier = @intFromEnum(Tier.Compatible), .Key = key }}).?;
}

pub fn display() Identity {
    const key = comptime selector.encode(&.{
        .{ .Name = names.SOURCE, .Value = .{ .Text = names.UEFI } },
        .{ .Name = names.PROTOCOL, .Value = .{ .Text = names.GOP } },
        .{ .Name = names.LINEAR, .Value = .{ .Flag = true } },
    }).?;
    return catalog.identity(.Display, &.{.{ .Tier = @intFromEnum(Tier.Compatible), .Key = key }}).?;
}

pub fn knownInterface(key: *const Selector) ?Interface {
    const first = comptime keyboard(1);
    if (selector.same(key, &first.Facts[0].Key)) return .Keyboard;
    const gop = comptime display();
    if (selector.same(key, &gop.Facts[0].Key)) return .Display;
    return null;
}
