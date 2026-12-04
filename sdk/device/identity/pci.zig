//! Canonical Selectors From Measured PCI Configuration

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const names = @import("sdk").device.strings.selector;
const selector = @import("sdk").device.identity.selector;

const Identity = @import("sdk").device.types.contract.Identity;
const Interface = @import("sdk").device.types.contract.Interface;
const Selector = @import("sdk").device.types.selector.Selector;
const Tier = @import("sdk").device.types.selector.Tier;

pub fn device(interface: Interface, vendor: u16, number: u16, class: u24) Identity {
    return catalog.identity(interface, &.{
        .{ .Tier = @intFromEnum(Tier.Hardware), .Key = model(vendor, number) },
        .{ .Tier = @intFromEnum(Tier.Compatible), .Key = category(class) },
    }).?;
}

pub fn model(vendor: u16, number: u16) Selector {
    var manufacturer: [@bitSizeOf(u16) / 4]u8 = undefined;
    var product: [@bitSizeOf(u16) / 4]u8 = undefined;
    return selector.encode(&.{
        .{ .Name = names.SOURCE, .Value = .{ .Text = names.PCI } },
        .{ .Name = names.VENDOR, .Value = .{ .Text = std.fmt.bufPrint(&manufacturer, names.VENDOR_FORMAT, .{vendor}) catch unreachable } },
        .{ .Name = names.DEVICE, .Value = .{ .Text = std.fmt.bufPrint(&product, names.VENDOR_FORMAT, .{number}) catch unreachable } },
    }).?;
}

pub fn category(class: u24) Selector {
    var classification: [@bitSizeOf(u24) / 4]u8 = undefined;
    return selector.encode(&.{
        .{ .Name = names.SOURCE, .Value = .{ .Text = names.PCI } },
        .{ .Name = names.CLASS, .Value = .{ .Text = std.fmt.bufPrint(&classification, names.CLASS_FORMAT, .{class}) catch unreachable } },
    }).?;
}
