//! Reusable Device Slots With Stable Identities And Kata Leases

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const guard = @import("asm").interrupts.guard;
const limits = @import("mirai").device.constants.instance.limits;
const messages = @import("mirai").device.strings.instance.messages;
const observer = @import("mirai").device.instance.observer;
const state = @import("mirai").kata.state;

const Completion = @import("mirai").device.types.instance.permit.Completion;
const Entry = @import("shared").device.types.inventory.Entry;
const Identity = @import("sdk").device.types.contract.Identity;
const Instance = @import("mirai").device.types.instance.record.Instance;
const Kata = @import("mirai").kata.types.kata.Kata;
const Kind = @import("mirai").device.types.instance.record.Kind;
const Permit = @import("mirai").device.types.instance.permit.Permit;
const Record = @import("mirai").device.types.instance.record.Record;
const Role = @import("shared").device.types.inventory.Role;

var records: [limits.MAX_INSTANCES]?Record = @splat(null);
var last_device: u64 = 0;
var last_handle: u64 = 0;
var last_operation: u64 = 0;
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
        return if (existing.Available and existing.Device.ParentID == parent and existing.Device.Role == role and
            std.meta.eql(existing.Device.Identity, identity)) identifier else null;
    }
    if (last_device == std.math.maxInt(u64) or catalog.inspect(&identity) == null) return null;
    for (&records) |*slot| {
        if (slot.* != null) continue;
        const identifier = last_device + 1;
        slot.* = .{ .Device = .{
            .ID = identifier,
            .Kind = kind,
            .Location = location,
            .Identity = identity,
            .ParentID = parent,
            .Role = role,
        } };
        last_device = identifier;
        changed();
        return identifier;
    }
    return null;
}

pub fn find(kind: Kind, location: u64) ?u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    for (&records) |*slot| {
        if (slot.*) |*entry| {
            if (entry.Device.Kind == kind and entry.Device.Location == location) return entry.Device.ID;
        }
    }
    return null;
}

pub fn slotOf(identifier: u64) ?usize {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (identifier == 0 or identifier > last_device) return null;
    for (&records, 0..) |*slot, index| {
        if (slot.*) |*entry| if (entry.Device.ID == identifier) return index;
    }
    return null;
}

pub fn next(after: u64) error{InvalidArgument}!?Entry {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (after > last_device) return error.InvalidArgument;
    var first: ?*const Record = null;
    for (&records) |*slot| {
        if (slot.*) |*entry| {
            if (entry.Device.ID <= after) continue;
            if (first == null or entry.Device.ID < first.?.Device.ID) first = entry;
        }
    }
    const item = first orelse return null;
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
    if (entry.Assignment != null or hasOperations(entry) or heldBy(owner.ID) != null) return error.Busy;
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

pub fn begin(owner: *const Kata, handle: u64) !Permit {
    const flags = guard.acquire();
    defer guard.release(flags);
    if (!state.owns(owner) or !live(owner)) return error.InvalidTarget;
    const entry = heldBy(owner.ID) orelse return error.InvalidTarget;
    const assignment = entry.Assignment.?;
    if (!entry.Available or !assignment.Committed or assignment.Handle != handle) return error.InvalidTarget;
    if (last_operation == std.math.maxInt(u64)) return error.CapacityReached;
    for (&entry.Operations) |*slot| {
        if (slot.* != null) continue;
        last_operation += 1;
        const permit: Permit = .{ .Instance = entry.Device.ID, .Lease = handle, .Ticket = last_operation };
        slot.* = permit;
        return permit;
    }
    return error.CapacityReached;
}

pub fn complete(permit: Permit) ?Completion {
    const flags = guard.acquire();
    defer guard.release(flags);
    const entry = record(permit.Instance) orelse return null;
    for (&entry.Operations) |*slot| {
        const pending = slot.* orelse continue;
        if (!std.meta.eql(pending, permit)) continue;
        slot.* = null;
        const assignment = entry.Assignment orelse return .Revoked;
        return if (entry.Available and assignment.Committed and assignment.Handle == permit.Lease) .Live else .Revoked;
    }
    return null;
}

fn hasOperations(entry: *const Record) bool {
    for (&entry.Operations) |*slot| if (slot.* != null) return true;
    return false;
}

pub fn forget(identifier: u64) bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    const index = slotOf(identifier) orelse return false;
    const entry = &records[index].?;
    if (entry.Available or entry.Assignment != null or hasOperations(entry)) return false;
    for (&records) |*slot| {
        if (slot.*) |*other| if (other.Device.ParentID == identifier) return false;
    }
    records[index] = null;
    changed();
    return true;
}

pub fn disable(identifier: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const first = record(identifier) orelse return;
    var subtree: [limits.MAX_INSTANCES]*Record = undefined;
    subtree[0] = first;
    var length: usize = 1;
    var index: usize = 0;
    var updated = false;
    while (index < length) : (index += 1) {
        const entry = subtree[index];
        updated = updated or entry.Available;
        entry.Available = false;
        for (&records) |*slot| {
            if (slot.*) |*candidate| {
                if (candidate.Device.ParentID != entry.Device.ID) continue;
                subtree[length] = candidate;
                length += 1;
            }
        }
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
    for (&records) |*slot| {
        if (slot.*) |*entry| {
            if (entry.Assignment) |assignment| if (assignment.Owner == identifier) return entry;
        }
    }
    return null;
}

fn record(identifier: u64) ?*Record {
    const index = slotOf(identifier) orelse return null;
    return &records[index].?;
}

fn live(owner: *const Kata) bool {
    return owner.State == .Alive or owner.State == .Sleeping;
}
