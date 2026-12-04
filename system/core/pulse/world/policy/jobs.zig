//! Expand Validated Rules Into Independent Installed Assignments

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const limits = @import("shared").device.constants.inventory;
const match = @import("pulse").devices.catalog.match;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Document = @import("pulse").world.types.parse.document.Document;
const Entry = @import("shared").device.types.inventory.Entry;
const Interface = @import("shared").bundle.types.manifest.descriptor.Interface;
const Job = @import("pulse").world.types.parse.document.Job;
const Rule = @import("pulse").world.types.parse.supervision.Rule;
const World = @import("pulse").world.types.parse.supervision.World;

pub fn make(allocator: std.mem.Allocator, world: *const World, drivers: []const Candidate, services: []const Candidate, inventory: []const Entry, boot_storage: ?u64) !Document {
    if (inventory.len > limits.MAX_INSTANCES) return error.InvalidInventory;
    var previous: u64 = 0;
    for (inventory, 0..) |*device, index| {
        if (device.ID <= previous or catalog.inspect(&device.Identity) == null or
            (device.Role == .Topology and (device.Assignment != .None or device.OwnerID != 0))) return error.InvalidInventory;
        if (device.ParentID != 0) {
            for (inventory[0..index]) |*ancestor| {
                if (ancestor.ID == device.ParentID and ancestor.Role == .Topology) break;
            } else return error.InvalidInventory;
        }
        previous = device.ID;
    }
    var arena = std.heap.ArenaAllocator.init(allocator);
    errdefer arena.deinit();
    const owned = arena.allocator();
    var jobs: std.ArrayList(Job) = .empty;
    for (world.Order) |index| {
        const rule = world.Rules[index];
        const prototype = try copyRule(owned, rule);
        if (!rule.Enabled) {
            try jobs.append(owned, prototype);
            continue;
        }
        switch (rule.Role) {
            .Service => |identity| {
                var job = prototype;
                job.Binary = try owned.dupe(u8, identity);
                if (!match.service(services, identity)) job.Admission = .{ .Refused = .ServiceUnavailable };
                try jobs.append(owned, job);
            },
            .Provider => |interface| try provision(owned, &jobs, prototype, interface, rule.Preferred, drivers, inventory, boot_storage),
        }
    }
    const order = try owned.alloc(usize, jobs.items.len);
    for (order, 0..) |*entry, index| entry.* = index;
    return .{ .Arena = arena, .Jobs = jobs.items, .Order = order };
}

fn provision(allocator: std.mem.Allocator, jobs: *std.ArrayList(Job), prototype: Job, interface: Interface, preferred: ?[]const u8, drivers: []const Candidate, inventory: []const Entry, boot_storage: ?u64) !void {
    const first = jobs.items.len;
    for (inventory) |*device| {
        if (device.Role != .Endpoint or device.Availability != .Available) continue;
        const identity = catalog.inspect(&device.Identity) orelse return error.InvalidInventory;
        if (identity.Interface != interface) continue;
        var job = prototype;
        job.InstanceID = device.ID;
        job.Interface = identity.Interface;
        if (interface == .Block and boot_storage == device.ID and device.Assignment == .Committed) {
            job.Admission = .Present;
            job.Selection = .BootPinned;
        } else {
            if (device.Assignment != .None) continue;
            const selected = match.driver(drivers, identity, preferred) catch |failure| {
                job.Admission = .{ .Refused = switch (failure) {
                    error.NoCompatible => .NoCompatible,
                    error.ProtocolMismatch => .ProtocolMismatch,
                    error.Ambiguous => .Ambiguous,
                    error.PreferenceInvalid => .PreferenceInvalid,
                } };
                try jobs.append(allocator, job);
                continue;
            };
            job.Binary = try allocator.dupe(u8, selected.Identity);
            job.Selection = if (preferred == null) .Automatic else .Preferred;
            job.Rank = selected.Rank;
        }
        try jobs.append(allocator, job);
    }
    if (jobs.items.len == first) {
        var absent = prototype;
        absent.Admission = .{ .Refused = .NoDevice };
        try jobs.append(allocator, absent);
    }
}

fn copyRule(allocator: std.mem.Allocator, rule: Rule) !Job {
    const after = try allocator.alloc([]const u8, rule.After.len);
    for (after, rule.After) |*output, name| output.* = try allocator.dupe(u8, name);
    return .{
        .Name = try allocator.dupe(u8, rule.Name),
        .Binary = &.{},
        .After = after,
        .Parameters = try allocator.dupe(u8, rule.Parameters),
        .Enabled = rule.Enabled,
        .Required = rule.Required,
        .Controller = rule.Controller,
        .Restarts = rule.Restarts,
        .Timeout = rule.Timeout,
    };
}
