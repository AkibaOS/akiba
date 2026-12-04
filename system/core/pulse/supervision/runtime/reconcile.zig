//! Apply One Consistent Device Inventory To The Running Plan

const std = @import("std");

const drive = @import("pulse").supervision.runtime.drive;
const inventory = @import("pulse").supervision.client.inventory;
const planning = @import("pulse").supervision.runtime.planning;
const policy = @import("pulse").supervision.plan.model;

const Context = @import("pulse").supervision.types.runtime.context.Context;
const Job = @import("pulse").world.types.parse.document.Job;
const Model = @import("pulse").supervision.types.plan.state.Model;

pub fn refresh(context: *Context) !void {
    if (!context.Watching or context.Phase == .Stopping or context.Phase == .Stopped) return;
    if (try inventory.revision() == context.Revision) return;
    const snapshot = try inventory.capture(context.Inventory);
    for (context.Plan.Jobs, 0..) |job, index| {
        const instance = job.InstanceID orelse continue;
        if (context.Plan.Services[index].Removed or snapshot.available(instance)) continue;
        policy.remove(context.Plan, index);
        context.Phase = .Degraded;
    }
    if (context.Disk.KataID != 0 and !snapshot.available(context.Disk.InstanceID)) {
        fail(context);
    } else if (!context.Plan.Stopping) {
        for (snapshot.Entries) |*entry| {
            if (entry.ID <= context.LastDevice or entry.Role != .Endpoint or entry.Availability != .Available) continue;
            try replace(context, snapshot.Entries.len);
            break;
        }
    }
    try inventory.watch(snapshot.Revision);
    context.Revision = snapshot.Revision;
    context.LastDevice = @max(context.LastDevice, snapshot.last());
}

fn replace(context: *Context, length: usize) !void {
    const old = context.Plan;
    const devices = context.Inventory[0..length];
    for (devices) |*device| {
        if (device.Role != .Endpoint or device.ID == context.Disk.InstanceID or device.Availability != .Available or
            device.Assignment != .Committed or device.OwnerID == 0) continue;
        for (old.Jobs, old.Services) |*job, *running| {
            if (job.InstanceID != device.ID or running.Removed or running.ID != device.OwnerID) continue;
            device.Assignment = .None;
            device.OwnerID = 0;
            break;
        }
    }
    const spare = 1 - context.ActiveBank;
    var next = try planning.build(old.Allocator, context.Banks[spare], context.Configuration, context.Disk.InstanceID, devices);
    for (old.Jobs, 0..) |*job, index| {
        if (old.Services[index].ID != 0 and matching(&next, job) == null) policy.remove(old, index);
    }
    try drive.drain(context);
    for (next.Jobs, next.Services) |*job, *service| {
        const prior = matching(old, job) orelse continue;
        if (!old.Services[prior].Removed) service.* = old.Services[prior];
    }
    next.Sequence = old.Sequence;
    old.* = next;
    context.ActiveBank = spare;
}

fn matching(model: *const Model, source: *const Job) ?usize {
    for (model.Jobs, 0..) |*job, index| {
        if (source.InstanceID == job.InstanceID and source.Interface == job.Interface and
            std.meta.eql(source.Admission, job.Admission) and std.mem.eql(u8, source.Name, job.Name) and
            std.mem.eql(u8, source.Binary, job.Binary)) return index;
    }
    return null;
}

pub fn fail(context: *Context) void {
    context.FailedShutdown = true;
    context.Phase = .Stopping;
    policy.shutdown(context.Plan);
}
