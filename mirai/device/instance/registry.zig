//! Boot Device Registration And Exclusive Kata Assignments

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const guard = @import("asm").interrupts.guard;
const limits = @import("mirai").device.constants.instance.limits;
const messages = @import("mirai").device.strings.instance.messages;
const observer = @import("mirai").device.instance.observer;
const state = @import("mirai").kata.state;

const Entry = @import("shared").device.types.inventory.Entry;
const Identity = @import("sdk").device.types.contract.Identity;
const Instance = @import("mirai").device.types.instance.record.Instance;
const Kata = @import("mirai").kata.types.kata.Kata;
const Kind = @import("mirai").device.types.instance.record.Kind;
const Record = @import("mirai").device.types.instance.record.Record;
const Role = @import("shared").device.types.inventory.Role;

var records: [limits.MAX_INSTANCES]Record = undefined;
var count: usize = 0;
var last_handle: u64 = 0;
var inventory_revision: u64 = 0;

pub fn revision() u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    return inventory_revision;
}

pub fn register(kind: Kind, location: u64, identity: Identity) ?u64 {
    return registerNode(kind, location, identity, 0, .Endpoint);
}

pub fn branch(kind: Kind, location: u64, identity: Identity) ?u64 {
    return registerNode(kind, location, identity, 0, .Topology);
}

pub fn child(kind: Kind, location: u64, identity: Identity, parent: u64) ?u64 {
    if (parent == 0) return null;
    return registerNode(kind, location, identity, parent, .Endpoint);
}

fn registerNode(kind: Kind, location: u64, identity: Identity, parent: u64, role: Role) ?u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (parent != 0) {
        const ancestor = record(parent) orelse return null;
        if (ancestor.Device.Role != .Topology or !ancestor.Available) return null;
    }
    if (find(kind, location)) |identifier| {
        const existing = record(identifier).?;
        return if (existing.Device.ParentID == parent and existing.Device.Role == role and
            std.meta.eql(existing.Device.Identity, identity)) identifier else null;
    }
    if (count == records.len or catalog.inspect(&identity) == null) return null;
    const identifier = count + 1;
    records[count] = .{ .Device = .{
        .ID = identifier,
        .Kind = kind,
        .Location = location,
        .Identity = identity,
        .ParentID = parent,
        .Role = role,
    } };
    count += 1;
    changed();
    return identifier;
}

pub fn find(kind: Kind, location: u64) ?u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    for (records[0..count]) |entry| {
        if (entry.Device.Kind == kind and entry.Device.Location == location) return entry.Device.ID;
    }
    return null;
}

pub fn next(after: u64) error{InvalidArgument}!?Entry {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (after > count) return error.InvalidArgument;
    if (after == count) return null;
    const item = records[@intCast(after)];
    return .{
        .ID = item.Device.ID,
        .Identity = item.Device.Identity,
        .Availability = if (item.Available) .Available else .Unavailable,
        .Assignment = if (item.Assignment) |held| if (held.Committed) .Committed else .Reserved else .None,
        .OwnerID = if (item.Assignment) |held| if (held.Committed) held.Owner else 0 else 0,
        .ParentID = item.Device.ParentID,
        .Role = item.Device.Role,
    };
}

pub fn reserve(identifier: u64, owner: *const Kata) !u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const entry = record(identifier) orelse return error.InvalidTarget;
    if (!entry.Available or entry.Device.Role != .Endpoint) return error.InvalidTarget;
    if (!state.owns(owner) or owner.Permanent or owner.CanProvision or owner.State != .Born) return error.InvalidState;
    if (entry.Assignment != null or heldBy(owner.ID) != null) return error.Busy;
    if (last_handle == std.math.maxInt(u64)) return error.CapacityReached;
    last_handle += 1;
    entry.Assignment = .{ .Owner = owner.ID, .Handle = last_handle };
    return last_handle;
}

pub fn commit(identifier: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const entry = heldBy(identifier) orelse return;
    entry.Assignment.?.Committed = true;
}

pub fn retire(identifier: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const entry = heldBy(identifier) orelse return;
    entry.Assignment = null;
}

pub fn handleFor(owner: *const Kata) ?u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (!state.owns(owner) or !live(owner)) return null;
    const entry = heldBy(owner.ID) orelse return null;
    const assignment = entry.Assignment.?;
    return if (entry.Available and assignment.Committed) assignment.Handle else null;
}

pub fn resolve(owner: *const Kata, handle: u64) ?Instance {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (!state.owns(owner) or !live(owner)) return null;
    const entry = heldBy(owner.ID) orelse return null;
    const assignment = entry.Assignment.?;
    return if (entry.Available and assignment.Committed and assignment.Handle == handle) entry.Device else null;
}

pub fn disable(identifier: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (identifier == 0 or identifier > count) return;
    const start: usize = @intCast(identifier - 1);
    var subtree: [limits.MAX_INSTANCES]bool = @splat(false);
    var updated = false;
    for (records[start..count], start..) |*entry, index| {
        const parent = entry.Device.ParentID;
        if (index != start and (parent == 0 or !subtree[@intCast(parent - 1)])) continue;
        subtree[index] = true;
        updated = updated or entry.Available;
        entry.Available = false;
    }
    if (updated) changed();
}

fn changed() void {
    if (inventory_revision == std.math.maxInt(u64)) @panic(messages.REVISION_EXHAUSTED);
    inventory_revision += 1;
    observer.changed(inventory_revision);
}

pub fn assignedOwner(identifier: u64) ?*Kata {
    const flags = guard.acquire();
    defer guard.release(flags);
    const entry = record(identifier) orelse return null;
    const assignment = entry.Assignment orelse return null;
    if (!assignment.Committed) return null;
    const kata = state.findByID(assignment.Owner) orelse return null;
    return if (live(kata)) kata else null;
}

fn heldBy(identifier: u64) ?*Record {
    for (records[0..count]) |*entry| {
        if (entry.Assignment) |assignment| if (assignment.Owner == identifier) return entry;
    }
    return null;
}

fn record(identifier: u64) ?*Record {
    if (identifier == 0 or identifier > count) return null;
    return &records[@intCast(identifier - 1)];
}

fn live(owner: *const Kata) bool {
    return owner.State == .Alive or owner.State == .Sleeping;
}
