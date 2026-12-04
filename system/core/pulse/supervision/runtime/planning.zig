//! Load Resident Driver Policy And Reuse Bounded Plan Buffers

const std = @import("std");

const bounds = @import("shared").device.constants.inventory;
const bundle = @import("shared").bundle.installed;
const jobs = @import("pulse").world.policy.jobs;
const parser = @import("pulse").world.parse.supervision;
const paths = @import("shared").location.strings.installed.paths;
const policy = @import("pulse").supervision.plan.model;
const storage = @import("pulse").supervision.client.storage;

const Bank = @import("pulse").supervision.types.runtime.planning.Bank;
const Configuration = @import("pulse").supervision.types.runtime.planning.Configuration;
const Entry = @import("shared").device.types.inventory.Entry;
const Job = @import("pulse").world.types.parse.document.Job;
const Model = @import("pulse").supervision.types.plan.state.Model;
const Service = @import("pulse").supervision.types.plan.state.Service;

pub fn read(allocator: std.mem.Allocator, afs: u64) !Configuration {
    const source = try storage.read(afs, allocator, paths.PULSE_WORLD);
    defer allocator.free(source);
    var world = try parser.parse(allocator, source);
    errdefer world.deinit();
    var client = storage.client(afs);
    const reader = bundle.source.fromAfs(&client);
    var drivers = try bundle.catalog.scan(reader, allocator, .SystemDriver);
    errdefer drivers.deinit();
    const services = try bundle.catalog.scan(reader, allocator, .SystemService);
    return .{ .World = world, .Drivers = drivers, .Services = services };
}

pub fn allocate(allocator: std.mem.Allocator, configuration: *const Configuration) !Bank {
    const capacity = configuration.World.Rules.len + bounds.MAX_INSTANCES;
    const entries = try allocator.alloc(Job, capacity);
    errdefer allocator.free(entries);
    const services = try allocator.alloc(Service, capacity);
    errdefer allocator.free(services);
    return .{ .Jobs = entries, .Services = services, .Order = try allocator.alloc(usize, capacity) };
}

pub fn release(allocator: std.mem.Allocator, bank: Bank) void {
    allocator.free(bank.Order);
    allocator.free(bank.Services);
    allocator.free(bank.Jobs);
}

pub fn build(allocator: std.mem.Allocator, bank: Bank, configuration: *const Configuration, boot: u64, devices: []const Entry) !Model {
    const entries = try jobs.project(bank.Jobs, &configuration.World, configuration.Drivers.Candidates, configuration.Services.Candidates, devices, boot);
    const order = bank.Order[0..entries.len];
    for (order, 0..) |*ordinal, index| ordinal.* = index;
    return policy.bind(allocator, entries, order, bank.Services[0..entries.len]);
}
