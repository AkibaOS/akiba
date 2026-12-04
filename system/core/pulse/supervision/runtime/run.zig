//! Load And Supervise The Installed Pulse World

const bounds = @import("shared").device.constants.inventory;
const drive = @import("pulse").supervision.runtime.drive;
const inbox = @import("pulse").supervision.runtime.inbox;
const inventory = @import("pulse").supervision.client.inventory;
const invoke = @import("shared").invocation.call.native;
const memory = @import("pulse").supervision.memory;
const planning = @import("pulse").supervision.runtime.planning;
const pulse = @import("pulse").supervision.inbox;

const BootDisk = @import("pulse").supervision.types.runtime.boot.BootDisk;
const Context = @import("pulse").supervision.types.runtime.context.Context;
const Entry = @import("shared").device.types.inventory.Entry;
const Failure = @import("shared").pulse.types.boot.control.Failure;
const Operation = @import("shared").pulse.types.boot.control.Operation;
const Query = @import("shared").invocation.types.protocol.Query;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start(weaver: u64, afs: u64, disk: BootDisk) !noreturn {
    const owner = invoke.call(.Query, @intFromEnum(Query.Kata), 0, 0, 0);
    if (owner.Status != @intFromEnum(Status.Success) or owner.Value == 0) return error.InvalidOwner;
    const allocator = memory.allocator();
    var configuration = try planning.read(allocator, afs);
    defer configuration.deinit();
    const scratch = try allocator.alloc(Entry, bounds.MAX_INSTANCES);
    defer allocator.free(scratch);
    const primary = try planning.allocate(allocator, &configuration);
    defer planning.release(allocator, primary);
    const alternate = try planning.allocate(allocator, &configuration);
    defer planning.release(allocator, alternate);
    const devices = try inventory.capture(scratch);
    var plan = try planning.build(allocator, primary, &configuration, disk.InstanceID, devices.Entries);
    var context: Context = .{
        .Plan = &plan,
        .WeaverID = weaver,
        .AfsID = afs,
        .Disk = disk,
        .Inventory = scratch,
        .Revision = devices.Revision,
        .LastDevice = devices.last(),
        .Configuration = &configuration,
        .Banks = .{ primary, alternate },
    };
    drive.run(&context) catch |failure| return drive.rollbackStartup(&context, failure);
    if (!drive.startupReady(&context)) return drive.rollbackStartup(&context, error.RequiredServiceUnavailable);
    inventory.watch(devices.Revision) catch |failure| return drive.rollbackStartup(&context, failure);
    report(null);
    context.Phase = if (drive.degraded(&context)) .Degraded else .Running;
    inbox.listen(&context);
}

pub fn failed(reason: Failure) noreturn {
    report(reason);
    pulse.listen();
}

fn report(reason: ?Failure) void {
    const operation: Operation = if (reason == null) .StartupReady else .StartupFailed;
    const result = invoke.call(.BootstrapWeaver, @intFromEnum(operation), if (reason) |failure| @intFromEnum(failure) else 0, 0, 0);
    if (result.Status != @intFromEnum(Status.Success)) pulse.stop(result.Status);
}
