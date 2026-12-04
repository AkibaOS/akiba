//! Apply Pulse Policy Using Real Weaver And Service Endpoints

const binary = @import("pulse").supervision.client.binary;
const defaults = @import("pulse").world.constants.defaults;
const driver = @import("pulse").supervision.client.driver;
const inventory = @import("pulse").supervision.client.inventory;
const policy = @import("pulse").supervision.plan.model;
const service = @import("pulse").supervision.client.service;

const Context = @import("pulse").supervision.types.runtime.context.Context;

pub fn run(context: *Context) !void {
    while (true) {
        switch (policy.next(context.Plan)) {
            .Start => |index| {
                const job = context.Plan.Jobs[index];
                const identifier = binary.start(context.WeaverID, job) catch |failure| {
                    if (failure == error.ShutdownFailed or failure == error.CollectionFailed) return error.BootstrapCleanupFailed;
                    policy.failed(context.Plan, index);
                    continue;
                };
                policy.started(context.Plan, index, identifier) catch |failure| {
                    service.stop(identifier, job.Timeout) catch return error.BootstrapCleanupFailed;
                    return failure;
                };
                const ready = if (job.InstanceID) |instance| ready: {
                    const interface = job.Interface orelse break :ready false;
                    break :ready driver.ready(identifier, instance, interface, job.Timeout);
                } else service.ready(identifier, job.Timeout);
                if (!ready) {
                    try service.stop(identifier, job.Timeout);
                    policy.failed(context.Plan, index);
                    continue;
                }
                try policy.ready(context.Plan, index);
            },
            .Stop => |index| try stop(context, index),
            .Idle => {
                if (context.Phase == .Stopping) try stopCore(context);
                return;
            },
        }
    }
}

pub fn drain(context: *Context) !void {
    while (policy.nextStop(context.Plan)) |index| try stop(context, index);
}

fn stop(context: *Context, index: usize) !void {
    try service.stop(context.Plan.Services[index].ID, context.Plan.Jobs[index].Timeout);
    policy.stopped(context.Plan, index);
}

pub fn rollbackStartup(context: *Context, failure: anyerror) anyerror {
    const plan = context.Plan;
    policy.shutdown(plan);
    var incomplete = failure == error.BootstrapCleanupFailed;
    var position = plan.Order.len;
    while (position != 0) {
        position -= 1;
        const index = plan.Order[position];
        const identifier = plan.Services[index].ID;
        if (identifier == 0) continue;
        service.stop(identifier, plan.Jobs[index].Timeout) catch {
            incomplete = true;
            continue;
        };
        policy.stopped(plan, index);
    }
    return if (incomplete) error.BootstrapCleanupFailed else failure;
}

pub fn outcome(context: *Context, identifier: u64) !void {
    try service.collect(identifier);
    if (policy.died(context.Plan, identifier)) return;
    if (identifier == context.WeaverID or identifier == context.Disk.KataID or identifier == context.AfsID) {
        if (identifier == context.WeaverID) context.WeaverID = 0;
        if (identifier == context.AfsID) context.AfsID = 0;
        if (identifier == context.Disk.KataID) {
            context.Disk.KataID = 0;
            policy.retirePresent(context.Plan, context.Disk.InstanceID, false);
        }
        context.Phase = .Degraded;
        policy.shutdown(context.Plan);
    }
}

pub fn startupReady(context: *const Context) bool {
    return context.Phase != .Degraded and policy.requiredReady(context.Plan);
}

pub fn degraded(context: *const Context) bool {
    for (context.Plan.Jobs, context.Plan.Services) |job, running| {
        if (job.Enabled and running.Stage != .Ready) return true;
    }
    return false;
}

fn stopCore(context: *Context) !void {
    if (context.WeaverID != 0) {
        try service.stop(context.WeaverID, defaults.TIMEOUT_TICKS);
        context.WeaverID = 0;
    }
    if (context.AfsID != 0) {
        try service.stop(context.AfsID, defaults.TIMEOUT_TICKS);
        context.AfsID = 0;
    }
    if (context.Disk.KataID != 0) {
        try service.stop(context.Disk.KataID, defaults.TIMEOUT_TICKS);
        context.Disk.KataID = 0;
        policy.retirePresent(context.Plan, context.Disk.InstanceID, true);
    }
    if (context.Watching) {
        try inventory.unwatch();
        context.Watching = false;
    }
    context.Phase = if (context.FailedShutdown) .Degraded else .Stopped;
}
