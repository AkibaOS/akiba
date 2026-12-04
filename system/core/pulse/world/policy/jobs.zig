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
    var arena = std.heap.ArenaAllocator.init(allocator);
    errdefer arena.deinit();
    const owned = arena.allocator();
    const buffer = try owned.alloc(Job, world.Rules.len + inventory.len);
    const jobs = try project(buffer, world, drivers, services, inventory, boot_storage);
    for (jobs) |*job| try own(owned, job);
    const order = try owned.alloc(usize, jobs.len);
    for (order, 0..) |*entry, index| entry.* = index;
    return .{ .Arena = arena, .Jobs = jobs, .Order = order };
}

pub fn project(buffer: []Job, world: *const World, drivers: []const Candidate, services: []const Candidate, inventory: []const Entry, boot_storage: ?u64) ![]Job {
    try validate(inventory);
    var jobs = std.ArrayList(Job).initBuffer(buffer);
    for (world.Order) |index| {
        const rule = world.Rules[index];
        const seed = prototype(rule);
        if (!rule.Enabled) {
            try jobs.appendBounded(seed);
            continue;
        }
        switch (rule.Role) {
            .Service => |identity| {
                var job = seed;
                job.Binary = identity;
                if (!match.service(services, identity)) job.Admission = .{ .Refused = .ServiceUnavailable };
                try jobs.appendBounded(job);
            },
            .Provider => |interface| try provision(&jobs, seed, interface, rule.Preferred, drivers, inventory, boot_storage),
        }
    }
    return jobs.items;
}

fn validate(inventory: []const Entry) !void {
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
}

fn provision(jobs: *std.ArrayList(Job), seed: Job, interface: Interface, preferred: ?[]const u8, drivers: []const Candidate, inventory: []const Entry, boot_storage: ?u64) !void {
    const first = jobs.items.len;
    for (inventory) |*device| {
        if (device.Role != .Endpoint or device.Availability != .Available) continue;
        const identity = catalog.inspect(&device.Identity) orelse return error.InvalidInventory;
        if (identity.Interface != interface) continue;
        var job = seed;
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
                try jobs.appendBounded(job);
                continue;
            };
            job.Binary = selected.Identity;
            job.Selection = if (preferred == null) .Automatic else .Preferred;
            job.Rank = selected.Rank;
        }
        try jobs.appendBounded(job);
    }
    if (jobs.items.len == first) {
        var absent = seed;
        absent.Admission = .{ .Refused = .NoDevice };
        try jobs.appendBounded(absent);
    }
}

fn prototype(rule: Rule) Job {
    return .{
        .Name = rule.Name,
        .Binary = &.{},
        .After = rule.After,
        .Parameters = rule.Parameters,
        .Enabled = rule.Enabled,
        .Required = rule.Required,
        .Controller = rule.Controller,
        .Restarts = rule.Restarts,
        .Timeout = rule.Timeout,
    };
}

fn own(allocator: std.mem.Allocator, job: *Job) !void {
    const after = try allocator.alloc([]const u8, job.After.len);
    for (job.After, after) |name, *output| output.* = try allocator.dupe(u8, name);
    job.After = after;
    job.Name = try allocator.dupe(u8, job.Name);
    job.Binary = try allocator.dupe(u8, job.Binary);
    job.Parameters = try allocator.dupe(u8, job.Parameters);
}
