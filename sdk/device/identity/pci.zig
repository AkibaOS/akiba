//! Canonical Selectors From Measured PCI Configuration

const std = @import("std");

const bounds = @import("sdk").device.constants.selector;
const catalog = @import("sdk").device.identity.catalog;
const names = @import("sdk").device.strings.selector;
const selector = @import("sdk").device.identity.selector;
const types = @import("sdk").device.types.pci;

const Fact = @import("sdk").device.types.selector.Fact;
const Field = @import("sdk").device.types.selector.Field;
const Identity = @import("sdk").device.types.contract.Identity;
const Interface = @import("sdk").device.types.contract.Interface;
const Model = types.Model;
const Profile = types.Profile;
const Selector = @import("sdk").device.types.selector.Selector;
const Tier = @import("sdk").device.types.selector.Tier;

pub fn device(interface: Interface, measured: Profile) Identity {
    var facts: [bounds.MAX_FACTS]Fact = undefined;
    var count: usize = 0;
    if (measured.Subsystem) |subsystem| {
        if (measured.Revision) |revision| {
            facts[count] = fact(.Hardware, identifier(measured.Model, subsystem, revision));
            count += 1;
        }
        facts[count] = fact(.Hardware, identifier(measured.Model, subsystem, null));
        count += 1;
    }
    if (measured.Revision) |revision| {
        facts[count] = fact(.Hardware, identifier(measured.Model, null, revision));
        count += 1;
    }
    facts[count] = fact(.Hardware, identifier(measured.Model, null, null));
    facts[count + 1] = fact(.Compatible, category(measured.Class));
    facts[count + 2] = fact(.Compatible, subclass(@truncate(measured.Class >> @bitSizeOf(u8))));
    return catalog.identity(interface, facts[0 .. count + 3]).?;
}

pub fn model(vendor: u16, number: u16) Selector {
    return identifier(.{ .Vendor = vendor, .Device = number }, null, null);
}

pub fn category(class: u24) Selector {
    var code: [@bitSizeOf(u24) / 4]u8 = undefined;
    return classKey(std.fmt.bufPrint(&code, names.CLASS_FORMAT, .{class}) catch unreachable);
}

fn subclass(class: u16) Selector {
    var code: [@bitSizeOf(u16) / 4]u8 = undefined;
    return classKey(std.fmt.bufPrint(&code, names.VENDOR_FORMAT, .{class}) catch unreachable);
}

fn classKey(code: []const u8) Selector {
    return selector.encode(&.{
        .{ .Name = names.SOURCE, .Value = .{ .Text = names.PCI } },
        .{ .Name = names.CLASS, .Value = .{ .Text = code } },
    }).?;
}

fn identifier(base: Model, subsystem: ?Model, revision: ?u8) Selector {
    var fields: [bounds.MAX_FIELDS]Field = undefined;
    var manufacturer: [@bitSizeOf(u16) / 4]u8 = undefined;
    var product: [@bitSizeOf(u16) / 4]u8 = undefined;
    var subvendor: [@bitSizeOf(u16) / 4]u8 = undefined;
    var subdevice: [@bitSizeOf(u16) / 4]u8 = undefined;
    var revision_code: [@bitSizeOf(u8) / 4]u8 = undefined;
    fields[0] = .{ .Name = names.SOURCE, .Value = .{ .Text = names.PCI } };
    fields[1] = idField(names.VENDOR, &manufacturer, base.Vendor);
    fields[2] = idField(names.DEVICE, &product, base.Device);
    var count: usize = 3;
    if (subsystem) |sub| {
        fields[count] = idField(names.SUBVENDOR, &subvendor, sub.Vendor);
        fields[count + 1] = idField(names.SUBDEVICE, &subdevice, sub.Device);
        count += 2;
    }
    if (revision) |code| {
        fields[count] = .{ .Name = names.REVISION, .Value = .{ .Text = std.fmt.bufPrint(&revision_code, names.REVISION_FORMAT, .{code}) catch unreachable } };
        count += 1;
    }
    return selector.encode(fields[0..count]).?;
}

fn idField(name: []const u8, buffer: []u8, value: u16) Field {
    return .{ .Name = name, .Value = .{ .Text = std.fmt.bufPrint(buffer, names.VENDOR_FORMAT, .{value}) catch unreachable } };
}

fn fact(tier: Tier, key: Selector) Fact {
    return .{ .Tier = @intFromEnum(tier), .Key = key };
}
