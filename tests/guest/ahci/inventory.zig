//! Observe Actual Inventory Calls From Pulse And An Unrelated Kata

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const copy = @import("mirai").user.copy.transfer;
const fixtures = @import("tests").guest.constants.ahci.fixture;
const harness = @import("tests").guest.postman.harness;
const instances = @import("mirai").device.instance.registry;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.drivers.input;
const locations = @import("tests").guest.constants.postman.transport;
const pci = @import("sdk").device.identity.pci;
const pci_fields = @import("shared").ahci.constants.discover.pci;
const platform = @import("sdk").device.identity.platform;
const timing = @import("tests").fixtures.constants.service;
const verify = @import("tests").guest.support.verify;

const Actor = @import("tests").guest.types.postman.fixtures.Actor;
const Entry = @import("shared").device.types.inventory.Entry;
const Operation = @import("tests").guest.types.postman.fixtures.Operation;
const Request = @import("shared").device.types.inventory.Operation;

pub fn prove(pulse: u64) !void {
    const owner = kata.state.findByID(pulse) orelse return error.InvalidFixture;
    var client = try harness.attach(.{
        .Owner = owner,
        .ID = pulse,
        .Code = fixtures.INVENTORY_CODE,
        .Data = fixtures.INVENTORY_DATA,
        .Stack = fixtures.INVENTORY_STACK,
    });
    const first = (try instances.next(0)) orelse return error.InvalidFixture;
    var last: u64 = 0;
    var keyboard = false;
    var ahci = false;
    var display = false;
    while (try instances.next(last)) |entry| {
        last = entry.ID;
        const identity = catalog.inspect(&entry.Identity) orelse return error.InvalidFixture;
        switch (identity.Interface) {
            .Keyboard => keyboard = identity.Facts.len == 1 and platform.knownInterface(&identity.Facts[0].Key) == .Keyboard,
            .Display => display = identity.Facts.len == 1 and platform.knownInterface(&identity.Facts[0].Key) == .Display,
            .Block => {
                const compatible = pci.category(pci_fields.AHCI_CLASS);
                if (catalog.rank(identity, &compatible)) |matched| ahci = ahci or matched.Tier == .Compatible;
            },
        }
    }
    const destination = client.Data + locations.OUTPUT_OFFSET;
    var wrong_size = query(0, 0);
    wrong_size.LetterType = @sizeOf(Entry) - 1;
    try harness.install(&client, &.{ query(0, destination), query(last, destination), query(last + 1, destination), query(0, 0), wrong_size, revisionCall() });
    try harness.start(&client);
    try harness.waitTimedStep(&client, 1, timing.TIMEOUT_TICKS);
    var entry: Entry = undefined;
    try copy.read(owner, std.mem.asBytes(&entry), destination);
    const record = try harness.resultIs(&client, 1, .Success, first.ID) and std.meta.eql(entry, first);
    try harness.advance(&client, 1);
    try harness.waitTimedStep(&client, 2, timing.TIMEOUT_TICKS);
    const end = try harness.resultIs(&client, 2, .Success, 0);
    try harness.advance(&client, 2);
    try harness.waitTimedStep(&client, 3, timing.TIMEOUT_TICKS);
    const cursor = try harness.resultIs(&client, 3, .InvalidArgument, 0);
    try harness.advance(&client, 3);
    try harness.waitTimedStep(&client, 4, timing.TIMEOUT_TICKS);
    const address = try harness.resultIs(&client, 4, .InvalidAddress, 0);
    try harness.advance(&client, 4);
    try harness.waitTimedStep(&client, 5, timing.TIMEOUT_TICKS);
    const size = try harness.resultIs(&client, 5, .InvalidArgument, 0);
    try harness.advance(&client, 5);
    try harness.waitTimedStep(&client, 6, timing.TIMEOUT_TICKS);
    const stamped = instances.revision() != 0 and try harness.resultIs(&client, 6, .Success, instances.revision());
    try harness.advance(&client, 6);
    verify.require(record and end and cursor and address and size and stamped and keyboard and ahci and display, labels.INVENTORY_WIRE);
    try unrelated();
}

fn unrelated() !void {
    var caller = try harness.create();
    defer harness.dispose(caller.ID);
    try harness.install(&caller, &.{ query(0, caller.Data + locations.OUTPUT_OFFSET), revisionCall() });
    try harness.start(&caller);
    try harness.waitTimedStep(&caller, 1, timing.TIMEOUT_TICKS);
    try harness.advance(&caller, 1);
    try harness.waitTimedStep(&caller, 2, timing.TIMEOUT_TICKS);
    verify.require(try harness.resultIs(&caller, 1, .InvalidCaller, 0) and
        try harness.resultIs(&caller, 2, .InvalidCaller, 0) and try harness.payloadIs(&caller, &.{}), labels.INVENTORY_AUTHORITY);
    try harness.advance(&caller, 2);
}

fn revisionCall() Operation {
    return .{ .Service = .DeviceInventory, .First = .{ .Immediate = @intFromEnum(Request.Revision) } };
}

fn query(after: u64, destination: u64) Operation {
    return .{
        .Service = .DeviceInventory,
        .First = .{ .Immediate = @intFromEnum(Request.Next) },
        .Second = after,
        .Third = destination,
        .LetterType = @sizeOf(Entry),
    };
}
