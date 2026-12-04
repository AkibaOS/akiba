//! Load And Supervise The Installed Pulse World

const std = @import("std");

const bounds = @import("shared").device.constants.inventory;
const bundle = @import("shared").bundle.installed;
const drive = @import("pulse").supervision.runtime.drive;
const inbox = @import("pulse").supervision.runtime.inbox;
const inventory = @import("pulse").supervision.client.inventory;
const invoke = @import("shared").invocation.call.native;
const jobs = @import("pulse").world.policy.jobs;
const memory = @import("pulse").supervision.memory;
const parser = @import("pulse").world.parse.supervision;
const paths = @import("shared").location.strings.installed.paths;
const policy = @import("pulse").supervision.plan.model;
const pulse = @import("pulse").supervision.inbox;
const storage = @import("pulse").supervision.client.storage;

const BootDisk = @import("pulse").supervision.types.runtime.boot.BootDisk;
const Context = @import("pulse").supervision.types.runtime.context.Context;
const Document = @import("pulse").world.types.parse.document.Document;
const Entry = @import("shared").device.types.inventory.Entry;
const Failure = @import("shared").pulse.types.boot.control.Failure;
const Operation = @import("shared").pulse.types.boot.control.Operation;
const Query = @import("shared").invocation.types.protocol.Query;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start(weaver: u64, afs: u64, disk: BootDisk) !noreturn {
    const owner = invoke.call(.Query, @intFromEnum(Query.Kata), 0, 0, 0);
    if (owner.Status != @intFromEnum(Status.Success) or owner.Value == 0) return error.InvalidOwner;
    const allocator = memory.allocator();
    const scratch = try allocator.alloc(Entry, bounds.MAX_INSTANCES);
    defer allocator.free(scratch);
    const devices = try inventory.capture(scratch);
    var document = try configured(allocator, afs, disk.InstanceID, devices.Entries);
    defer document.deinit();
    var plan = try policy.init(allocator, &document);
    defer policy.deinit(&plan);
    var context: Context = .{
        .Plan = &plan,
        .WeaverID = weaver,
        .AfsID = afs,
        .Disk = disk,
        .Inventory = scratch,
        .Revision = devices.Revision,
    };
    drive.run(&context) catch |failure| return drive.rollbackStartup(&context, failure);
    if (!drive.startupReady(&context)) return drive.rollbackStartup(&context, error.RequiredServiceUnavailable);
    inventory.watch(devices.Revision) catch |failure| return drive.rollbackStartup(&context, failure);
    report(null);
    context.Phase = if (drive.degraded(&context)) .Degraded else .Running;
    inbox.listen(&context);
}

fn configured(allocator: std.mem.Allocator, afs: u64, boot_instance: u64, devices: []const Entry) !Document {
    const source = try storage.read(afs, allocator, paths.PULSE_WORLD);
    defer allocator.free(source);
    var world = try parser.parse(allocator, source);
    defer world.deinit();
    var client = storage.client(afs);
    const reader = bundle.source.fromAfs(&client);
    var drivers = try bundle.catalog.scan(reader, allocator, .SystemDriver);
    defer drivers.deinit();
    var services = try bundle.catalog.scan(reader, allocator, .SystemService);
    defer services.deinit();
    return jobs.make(allocator, &world, drivers.Candidates, services.Candidates, devices, boot_instance);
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
