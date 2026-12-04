//! Exercise Two Real AHCI Instances And Secondary Driver Reattachment

const std = @import("std");

const ahci = @import("shared").ahci;
const attachment = @import("mirai").device.ahci.attachment;
const backend = @import("mirai").device.ahci.storage;
const catalog = @import("sdk").device.identity.catalog;
const codec = @import("shared").ahci.discover.location;
const copy = @import("mirai").user.copy.transfer;
const driver = @import("sdk").device.constants.messages;
const fixture = @import("tests").phase.constants.storage;
const guard = @import("asm").interrupts.guard;
const harness = @import("tests").guest.postman.harness;
const instances = @import("mirai").device.instance.registry;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.drivers.input;
const locations = @import("tests").guest.constants.postman.transport;
const magic = @import("sdk").afs.constants.magic;
const pci = @import("mirai").device.pci.configuration;
const pci_fields = @import("shared").ahci.constants.discover.pci;
const pci_identity = @import("sdk").device.identity.pci;
const protocol = @import("sdk").storage.constants.postman;
const quarantine = @import("mirai").device.ahci.quarantine;
const sensei = @import("mirai").sensei;
const service = @import("shared").pulse.constants.supervision.protocol;
const timing = @import("tests").fixtures.constants.service;
const verify = @import("tests").guest.support.verify;

const Actor = @import("tests").guest.types.postman.fixtures.Actor;
const Call = @import("sdk").postman.types.call.Call;
const DeviceOperation = @import("shared").device.types.operation.Operation;
const Offer = @import("sdk").device.types.offer.Offer;
const Operation = @import("tests").guest.types.postman.fixtures.Operation;
const Read = @import("shared").ahci.types.device.invocation.Read;
const InventoryOperation = @import("shared").device.types.inventory.Operation;
const Location = ahci.types.discover.selection.Location;
const Kata = @import("mirai").kata.types.kata.Kata;

pub fn prove(pulse: u64, primary: u64) !void {
    const device = instances.find(.Ahci, fixture.LOCATION) orelse return error.SecondaryDeviceMissing;
    const secondary = instances.assignedOwner(device) orelse return error.SecondaryDriverMissing;
    const identifier = secondary.ID;
    const previous = instances.handleFor(secondary) orelse return error.SecondaryDriverMissing;
    try inventory(primary, device);
    try denyOutside(primary, identifier);
    var client = try harness.attach(.{ .Owner = kata.state.findByID(pulse).?, .ID = pulse, .Code = fixture.CODE, .Data = fixture.DATA, .Stack = fixture.STACK });
    try harness.install(&client, &([_]Operation{harness.call(&client)} ** 11));
    try read(&client, primary, 1, false);
    try read(&client, identifier, 2, true);
    verify.require(primary != identifier, labels.TWO_DISKS);
    try harness.descriptorFor(&client, identifier, service.SERVICE_STOP, 0, 0);
    try harness.advance(&client, 2);
    try expect(&client, identifier, 3, service.SERVICE_STOPPED, 0);
    const until = sensei.state.getState().Ticks + timing.RECOVERY_TICKS;
    while (sensei.state.getState().Ticks < until) {
        if (instances.assignedOwner(device)) |replacement| {
            if (replacement.ID != identifier) {
                const handle = instances.handleFor(replacement) orelse return error.SecondaryDriverMissing;
                try harness.descriptorFor(&client, replacement.ID, driver.QUERY, 0, @sizeOf(Offer));
                try harness.advance(&client, 3);
                try harness.waitTimedStep(&client, 4, timing.TIMEOUT_TICKS);
                const header = try harness.header(&client);
                const valid = try harness.resultIs(&client, 4, .Success, @sizeOf(Offer)) and header.Sender == replacement.ID and
                    header.Type == driver.OFFER and header.Length == @sizeOf(Offer) and header.ReplyTicket == 0;
                var offer: Offer = undefined;
                if (valid) try copy.read(client.Owner, std.mem.asBytes(&offer), client.Data + locations.OUTPUT_OFFSET);
                verify.require(valid and offer.Interface == 2 and offer.Version == 1, labels.BLOCK_OFFER);
                try stale(replacement.ID, previous, handle);
                try read(&client, primary, 5, false);
                try read(&client, replacement.ID, 6, true);
                verify.require(handle != previous, labels.REBOUND_DISK);
                const outside: u64 = fixture.LAST - fixture.FIRST + 1;
                try harness.input(&client, std.mem.asBytes(&outside));
                try harness.descriptorFor(&client, replacement.ID, protocol.READ, @sizeOf(u64), 0);
                try harness.advance(&client, 6);
                try expect(&client, replacement.ID, 7, protocol.REFUSED, 0);
                try read(&client, replacement.ID, 8, true);
                verify.require(true, labels.READ_REFUSAL);
                const location = try codec.decode(fixture.LOCATION);
                const fresh = try recreate(location, device, replacement.ID, handle, primary);
                const new_owner = instances.assignedOwner(fresh) orelse return error.SecondaryDriverMissing;
                const fresh_handle = instances.handleFor(new_owner) orelse return error.SecondaryDriverMissing;
                try read(&client, new_owner.ID, 9, true);
                try attachment.verifyDetached(location);
                const operation = try instances.begin(new_owner, fresh_handle);
                const before_revision = instances.revision();
                const watcher = try watch(client.Owner, before_revision);
                const removed_id = new_owner.ID;
                const retired_revision = revoked: {
                    const flags = guard.acquire();
                    defer guard.release(flags);
                    quarantine.retain(location.Address);
                    const revision = instances.revision();
                    quarantine.retain(location.Address);
                    const unavailable = (try instances.next(fresh - 1)) orelse return error.SecondaryDeviceMissing;
                    verify.require(unavailable.ID == fresh and unavailable.Availability == .Unavailable and
                        unavailable.Assignment == .Committed, labels.INVENTORY_UNAVAILABLE);
                    const parent = (try instances.next(unavailable.ParentID - 1)) orelse return error.InvalidInventoryState;
                    verify.require(parent.ID == unavailable.ParentID and parent.Role == .Topology and
                        parent.Availability == .Unavailable and instances.resolve(new_owner, fresh_handle) == null and
                        revision == before_revision + 1 and instances.revision() == revision, labels.RETIRED_TREE);
                    break :revoked revision;
                };
                const reconciled = try retired(removed_id);
                verify.require(reconciled and kata.state.findByID(primary) != null and
                    kata.completion.storage.ownerOf(removed_id) == null, labels.RECONCILED_REMOVAL);
                try acknowledge(&watcher, retired_revision, removed_id);
                var other = operation;
                other.Ticket += 1;
                verify.require(!instances.forget(fresh) and instances.complete(other) == null and
                    instances.complete(operation) == .Revoked and instances.complete(operation) == null, labels.REMOVAL_FENCE);
                const pending = try kata.create.createFor(client.Owner);
                defer kata.destroy.destroy(pending) catch @panic(labels.DISK_CLEANUP);
                if (instances.reserve(fresh, pending)) |_| return error.UnavailableDiskRebound else |failure| {
                    if (failure != error.InvalidTarget) return failure;
                }
                try read(&client, primary, 10, false);
                verify.require(true, labels.BLOCKED_CONTROLLER);
                try harness.descriptorFor(&client, removed_id, driver.QUERY, 0, @sizeOf(Offer));
                try harness.advance(&client, 10);
                try harness.waitTimedStep(&client, 11, timing.TIMEOUT_TICKS);
                verify.require(try harness.resultIs(&client, 11, .InvalidPeer, 0), labels.UNAVAILABLE_READY);
                try harness.advance(&client, 11);
                return;
            }
        }
        try sensei.run.yield();
    }
    return error.SecondaryRebindDeadline;
}

fn recreate(location: Location, device: u64, old_driver: u64, old_handle: u64, primary: u64) !u64 {
    try attachment.verifyDetached(location);
    instances.disable(device);
    if (!try retired(old_driver) or !instances.forget(device)) return error.SecondaryRebindDeadline;
    const measured = (try ahci.discover.pci.inspect(pci.source(), location.Address)) orelse return error.SecondaryDeviceMissing;
    const fresh = try backend.register(location, measured.Identity);
    const deadline = sensei.state.getState().Ticks + timing.RECOVERY_TICKS;
    while (sensei.state.getState().Ticks < deadline) {
        if (instances.assignedOwner(fresh)) |owner| {
            const handle = instances.handleFor(owner) orelse return error.SecondaryDriverMissing;
            verify.require(fresh > device and owner.ID != old_driver and handle != old_handle and
                instances.resolve(owner, old_handle) == null and kata.state.findByID(primary) != null, labels.RECONCILED_ARRIVAL);
            return fresh;
        }
        try sensei.run.yield();
    }
    verify.require(false, labels.RECONCILED_ARRIVAL);
    return error.SecondaryRebindDeadline;
}

fn retired(identifier: u64) !bool {
    const deadline = sensei.state.getState().Ticks + timing.RECOVERY_TICKS;
    while (sensei.state.getState().Ticks < deadline) {
        if (kata.state.findByID(identifier) == null and kata.completion.storage.ownerOf(identifier) == null) return true;
        try sensei.run.yield();
    }
    return false;
}

fn watch(owner: *Kata, revision: u64) !Actor {
    var actor = try harness.attach(.{ .Owner = owner, .ID = owner.ID, .Code = fixture.WATCH_CODE, .Data = fixture.WATCH_DATA, .Stack = fixture.WATCH_STACK });
    var receive = harness.receive(&actor, locations.OUTPUT_BYTES);
    receive.Service = .ReceiveActivity;
    var timed = receive;
    timed.LetterType = locations.DEADLINE_TICKS;
    const subscribe: Operation = .{ .Service = .DeviceInventory, .First = .{ .Immediate = @intFromEnum(InventoryOperation.Watch) }, .Second = revision };
    var commit = subscribe;
    commit.Second += 1;
    try harness.install(&actor, &.{ subscribe, receive, receive, receive, commit, timed });
    try harness.start(&actor);
    try harness.waitTimedStep(&actor, 1, timing.TIMEOUT_TICKS);
    verify.require(try harness.resultIs(&actor, 1, .Success, revision), labels.WATCH_START);
    try harness.advance(&actor, 1);
    try harness.waitBlocked(&actor);
    return actor;
}

fn acknowledge(actor: *const Actor, revision: u64, retired_id: u64) !void {
    try harness.waitTimedStep(actor, 2, timing.TIMEOUT_TICKS);
    const awakened = try harness.resultIs(actor, 2, .DeviceChanged, revision) or try harness.resultIs(actor, 2, .ChildReady, retired_id);
    try harness.advance(actor, 2);
    try harness.waitTimedStep(actor, 3, timing.TIMEOUT_TICKS);
    const first = try harness.resultIs(actor, 3, .DeviceChanged, revision);
    try harness.advance(actor, 3);
    try harness.waitTimedStep(actor, 4, timing.TIMEOUT_TICKS);
    const repeat = try harness.resultIs(actor, 4, .DeviceChanged, revision);
    try harness.advance(actor, 4);
    try harness.waitTimedStep(actor, 5, timing.TIMEOUT_TICKS);
    const committed = try harness.resultIs(actor, 5, .Success, revision);
    try harness.advance(actor, 5);
    try harness.waitTimedStep(actor, 6, timing.TIMEOUT_TICKS);
    verify.require(awakened and first and repeat and committed and try harness.resultIs(actor, 6, .TimedOut, 0), labels.WATCH_CHANGE);
    try harness.advance(actor, 6);
}

fn inventory(primary: u64, secondary: u64) !void {
    const owner = kata.state.findByID(primary) orelse return error.PrimaryDeviceMissing;
    const handle = instances.handleFor(owner) orelse return error.PrimaryDeviceMissing;
    const first = instances.resolve(owner, handle) orelse return error.PrimaryDeviceMissing;
    var seen_primary = false;
    var seen_secondary = false;
    var parent_primary: u64 = 0;
    var parent_secondary: u64 = 0;
    var cursor: u64 = 0;
    while (try instances.next(cursor)) |entry| {
        if (entry.ID <= cursor) return error.InvalidInventoryOrder;
        cursor = entry.ID;
        if (entry.ID == first.ID or entry.ID == secondary) {
            const reported = catalog.inspect(&entry.Identity) orelse return error.InvalidInventoryState;
            const location = try codec.decode(if (entry.ID == first.ID) first.Location else fixture.LOCATION);
            const source = pci.source();
            const identifier_word = source.Read(source.Context, location.Address, pci_fields.IDENTIFIER_OFFSET);
            const hardware = pci_identity.model(@truncate(identifier_word), @truncate(identifier_word >> @bitSizeOf(u16)));
            const rank = catalog.rank(reported, &hardware) orelse return error.InvalidInventoryState;
            if (reported.Interface != .Block or rank.Tier != .Hardware or
                entry.Availability != .Available or entry.Assignment != .Committed) return error.InvalidInventoryState;
            if (entry.ID == first.ID) {
                seen_primary = true;
                parent_primary = entry.ParentID;
            }
            if (entry.ID == secondary) {
                seen_secondary = true;
                parent_secondary = entry.ParentID;
            }
        }
    }
    const refused = if (instances.next(std.math.maxInt(u64))) |_| false else |failure| failure == error.InvalidArgument;
    verify.require(first.ID != secondary and seen_primary and seen_secondary and refused, labels.INVENTORY_DISKS);
    verify.require(parent_primary != 0 and parent_secondary != 0 and parent_primary != parent_secondary and
        try topologyOnly(parent_primary) and try topologyOnly(parent_secondary), labels.INVENTORY_PARENTS);
}

fn topologyOnly(identifier: u64) !bool {
    const entry = (try instances.next(identifier - 1)) orelse return false;
    if (entry.ID != identifier or entry.Role != .Topology or entry.Assignment != .None) return false;
    const owner = try kata.create.create();
    defer kata.destroy.destroy(owner) catch unreachable;
    if (instances.reserve(identifier, owner)) |_| return false else |failure| return failure == error.InvalidTarget;
}

fn denyOutside(primary: u64, secondary: u64) !void {
    var client = try harness.create();
    defer harness.dispose(client.ID);
    try harness.install(&client, &.{ harness.call(&client), harness.call(&client) });
    for ([_]u64{ primary, secondary }, 1..) |identifier, step| {
        try prepareRead(&client, identifier, 0);
        if (step == 1) try harness.start(&client) else try harness.advance(&client, step - 1);
        try expect(&client, identifier, step, protocol.REFUSED, 0);
        var bytes: [fixture.BLOCK_BYTES]u8 = undefined;
        try copy.read(client.Owner, &bytes, client.Data + fixture.OUTPUT);
        if (!std.mem.allEqual(u8, &bytes, locations.GUARD_BYTE)) return error.InvalidDiskReply;
    }
    try harness.advance(&client, 2);
    verify.require(true, labels.UNRELATED_DISK);
}

fn prepareRead(client: *const Actor, identifier: u64, sector: u64) !void {
    try harness.input(client, std.mem.asBytes(&sector));
    try harness.descriptorFor(client, identifier, protocol.READ, @sizeOf(u64), fixture.BLOCK_BYTES);
    var descriptor: Call = undefined;
    try copy.read(client.Owner, std.mem.asBytes(&descriptor), client.Data + locations.CALL_OFFSET);
    descriptor.Reply = client.Data + fixture.OUTPUT;
    try copy.write(client.Owner, client.Data + locations.CALL_OFFSET, std.mem.asBytes(&descriptor));
}

fn read(client: *const Actor, identifier: u64, step: usize, secondary: bool) !void {
    try prepareRead(client, identifier, 0);
    if (step == 1) try harness.start(client) else try harness.advance(client, step - 1);
    try expect(client, identifier, step, protocol.SECTOR, fixture.BLOCK_BYTES);
    var bytes: [fixture.BLOCK_BYTES]u8 = undefined;
    try copy.read(client.Owner, &bytes, client.Data + fixture.OUTPUT);
    if (secondary) {
        if (!std.mem.allEqual(u8, &bytes, fixture.SENTINEL)) return error.WrongSecondaryData;
    } else if (std.mem.readInt(u64, bytes[0..@sizeOf(u64)], .little) != magic.SIGNATURE) return error.WrongPrimaryData;
}

fn stale(identifier: u64, previous: u64, handle: u64) !void {
    const owner = kata.state.findByID(identifier) orelse return error.SecondaryDriverMissing;
    var caller = try harness.attach(.{ .Owner = owner, .ID = identifier, .Code = fixture.CODE, .Data = fixture.DATA, .Stack = fixture.STACK });
    const request: Read = .{ .Sector = fixture.FIRST, .Destination = caller.Data + fixture.OUTPUT };
    try harness.input(&caller, std.mem.asBytes(&request));
    const invalid: Operation = .{ .Service = .Device, .First = .{ .Immediate = @intFromEnum(DeviceOperation.BlockRead) }, .Second = previous, .Third = caller.Data + locations.INPUT_OFFSET };
    var valid = invalid;
    valid.Second = handle;
    try harness.install(&caller, &.{ invalid, valid });
    try harness.start(&caller);
    try harness.waitStep(&caller, 1);
    const denied = try harness.resultIs(&caller, 1, .InvalidCaller, 0);
    try harness.advance(&caller, 1);
    try harness.waitStep(&caller, 2);
    verify.require(denied and try harness.resultIs(&caller, 2, .Success, 0), labels.STALE_DISK);
    try harness.advance(&caller, 2);
}

fn expect(client: *const Actor, identifier: u64, step: usize, kind: u64, length: usize) !void {
    try harness.waitTimedStep(client, step, timing.TIMEOUT_TICKS);
    const header = try harness.header(client);
    if (!try harness.resultIs(client, step, .Success, length) or header.Sender != identifier or header.Type != kind or header.Length != length or header.ReplyTicket != 0) return error.InvalidDiskReply;
}
