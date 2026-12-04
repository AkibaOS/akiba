//! Keep Dependency And Restart Policy In Pulse

const std = @import("std");

const Action = @import("pulse").supervision.types.plan.state.Action;
const Document = @import("pulse").world.types.parse.document.Document;
const Job = @import("pulse").world.types.parse.document.Job;
const Model = @import("pulse").supervision.types.plan.state.Model;
const Service = @import("pulse").supervision.types.plan.state.Service;

pub fn init(allocator: std.mem.Allocator, document: *const Document) !Model {
    const services = try allocator.alloc(Service, document.Jobs.len);
    return bind(allocator, document.Jobs, document.Order, services);
}

pub fn bind(allocator: std.mem.Allocator, jobs: []const Job, order: []const usize, services: []Service) Model {
    for (jobs, services) |job, *service| {
        service.* = .{ .Stage = switch (job.Admission) {
            .Launch => .Pending,
            .Present => .Ready,
            .Refused => .Unavailable,
        } };
    }
    return .{ .Allocator = allocator, .Jobs = jobs, .Order = order, .Services = services };
}

pub fn deinit(model: *Model) void {
    model.Allocator.free(model.Services);
    model.* = undefined;
}

pub fn nextStop(model: *const Model) ?usize {
    var index = model.Order.len;
    while (index != 0) {
        index -= 1;
        const ordinal = model.Order[index];
        const service = model.Services[ordinal];
        if (service.ID != 0 and (service.NeedsStop or model.Stopping)) return ordinal;
    }
    return null;
}

pub fn next(model: *const Model) Action {
    if (nextStop(model)) |index| return .{ .Stop = index };
    if (model.Stopping) return .Idle;
    for (model.Order) |ordinal| if (eligible(model, ordinal)) return .{ .Start = ordinal };
    return .Idle;
}

pub fn started(model: *Model, index: usize, identifier: u64) !void {
    if (index >= model.Services.len or identifier == 0 or !eligible(model, index)) return error.InvalidState;
    for (model.Services) |other| if (other.ID == identifier) return error.InvalidState;
    const service = &model.Services[index];
    service.ID = identifier;
    service.Stage = .Starting;
    service.Starts +|= 1;
    service.StartedAt = advance(model);
}

pub fn ready(model: *Model, index: usize) !void {
    if (index >= model.Services.len or model.Services[index].Stage != .Starting or model.Services[index].ID == 0)
        return error.InvalidState;
    model.Services[index].Stage = .Ready;
}

pub fn failed(model: *Model, index: usize) void {
    const service = &model.Services[index];
    service.ID = 0;
    service.Stage = if (service.Removed) .Unavailable else .Failed;
    service.Failures +|= 1;
    service.NeedsStop = false;
    invalidateDependents(model);
}

pub fn died(model: *Model, identifier: u64) bool {
    if (identifier == 0) return false;
    for (model.Services, 0..) |service, index| {
        if (service.ID != identifier) continue;
        failed(model, index);
        return true;
    }
    return false;
}

pub fn stopped(model: *Model, index: usize) void {
    const service = &model.Services[index];
    service.ID = 0;
    service.Stage = if (service.Removed) .Unavailable else if (model.Stopping) .Stopped else .Pending;
    service.NeedsStop = false;
    service.StoppedAt = advance(model);
}

pub fn remove(model: *Model, index: usize) void {
    const service = &model.Services[index];
    if (service.Removed) return;
    service.Removed = true;
    service.Stage = .Unavailable;
    service.NeedsStop = service.ID != 0;
    invalidateDependents(model);
}

pub fn retirePresent(model: *Model, instance: u64, orderly: bool) void {
    for (model.Jobs, model.Services, 0..) |job, *service, index| {
        if (job.Admission != .Present or job.InstanceID != instance or service.Stage != .Ready) continue;
        if (orderly) stopped(model, index) else failed(model, index);
        return;
    }
}

pub fn shutdown(model: *Model) void {
    model.Stopping = true;
}

fn eligible(model: *const Model, index: usize) bool {
    const service = model.Services[index];
    if (model.Stopping or service.Removed or !model.Jobs[index].Enabled or model.Jobs[index].Admission != .Launch or service.ID != 0 or
        (service.Stage != .Pending and service.Stage != .Failed) or service.Failures > model.Jobs[index].Restarts) return false;
    return dependenciesReady(model, index);
}

pub fn requiredReady(model: *const Model) bool {
    for (model.Jobs) |job| {
        if (job.Enabled and job.Required and !groupReady(model, job.Name)) return false;
    }
    return true;
}

fn dependenciesReady(model: *const Model, index: usize) bool {
    for (model.Jobs[index].After) |name| if (!groupReady(model, name)) return false;
    return true;
}

fn groupReady(model: *const Model, name: []const u8) bool {
    for (model.Jobs, model.Services) |job, service| {
        if (job.Enabled and service.Stage == .Ready and !service.NeedsStop and std.mem.eql(u8, job.Name, name)) return true;
    }
    return false;
}

fn invalidateDependents(model: *Model) void {
    for (model.Order) |index| {
        const service = &model.Services[index];
        if (service.ID != 0 and !dependenciesReady(model, index)) service.NeedsStop = true;
    }
}

fn advance(model: *Model) u64 {
    model.Sequence +|= 1;
    return model.Sequence;
}
