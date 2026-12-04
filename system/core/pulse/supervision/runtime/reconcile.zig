//! Reconcile Removed Endpoints Against A Consistent Inventory

const inventory = @import("pulse").supervision.client.inventory;
const policy = @import("pulse").supervision.plan.model;

const Context = @import("pulse").supervision.types.runtime.context.Context;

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
    if (context.Disk.KataID != 0 and !snapshot.available(context.Disk.InstanceID)) fail(context);
    try inventory.watch(snapshot.Revision);
    context.Revision = snapshot.Revision;
}

pub fn fail(context: *Context) void {
    context.FailedShutdown = true;
    context.Phase = .Stopping;
    policy.shutdown(context.Plan);
}
