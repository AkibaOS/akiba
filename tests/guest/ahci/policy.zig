//! Plan From The Installed Descriptor And The Actual Native Inventory

const std = @import("std");

const discover = @import("mirai").device.ahci.discover;
const driver = @import("shared").bundle.manifest.driver;
const files = @import("tests").fixtures.strings.policy;
const instances = @import("mirai").device.instance.registry;
const jobs = @import("pulse").world.policy.jobs;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.ahci.policy;
const limits = @import("shared").device.constants.inventory;
const manifest = @import("shared").bundle.manifest.read;
const memory = @import("mirai").memory.allocator.native;
const policy = @import("pulse").supervision.plan.model;
const verify = @import("tests").guest.support.verify;
const world = @import("pulse").world.parse.supervision;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Entry = @import("shared").device.types.inventory.Entry;

pub fn capture(allocator: std.mem.Allocator) ![]Entry {
    try discover.scan();
    var entries: std.ArrayList(Entry) = .empty;
    defer entries.deinit(allocator);
    var cursor: u64 = 0;
    while (try instances.next(cursor)) |device| {
        if (entries.items.len == limits.MAX_INSTANCES or device.ID <= cursor) return error.InvalidInventory;
        try entries.append(allocator, device);
        cursor = device.ID;
    }
    return entries.toOwnedSlice(allocator);
}

pub fn prove(bytes: []const u8, image: []const u8, initial: []const Entry, boot_driver: u64) !void {
    const allocator = memory.get();
    var configuration = try world.parse(allocator, files.WORLD);
    defer configuration.deinit();
    var description = try manifest.parse(allocator, bytes);
    description.Provider = driver.declaration(description, image) orelse return error.InvalidInventory;
    const candidate: Candidate = .{ .Identity = files.IDENTITY, .State = .{ .Description = description } };
    var proposed = try jobs.make(allocator, &configuration, &.{candidate}, &.{}, initial, null);
    defer proposed.deinit();
    verify.require(proposed.Jobs.len == 2 and proposed.Jobs[0].Admission == .Launch and proposed.Jobs[1].Admission == .Launch and
        proposed.Jobs[0].InstanceID != null and proposed.Jobs[1].InstanceID != null and
        proposed.Jobs[0].InstanceID.? < proposed.Jobs[1].InstanceID.? and
        std.mem.eql(u8, proposed.Jobs[0].Binary, files.IDENTITY) and std.mem.eql(u8, proposed.Jobs[1].Binary, files.IDENTITY), labels.SELECTED);
    const owner = kata.state.findByID(boot_driver) orelse return error.InvalidInventory;
    const handle = instances.handleFor(owner) orelse return error.InvalidInventory;
    const boot = instances.resolve(owner, handle) orelse return error.InvalidInventory;
    const live = try capture(allocator);
    defer allocator.free(live);
    var preserved = try jobs.make(allocator, &configuration, &.{candidate}, &.{}, live, boot.ID);
    defer preserved.deinit();
    var state = try policy.init(allocator, &preserved);
    defer policy.deinit(&state);
    verify.require(preserved.Jobs.len == 1 and preserved.Jobs[0].Admission == .Present and
        preserved.Jobs[0].InstanceID == boot.ID and policy.next(&state) == .Idle and policy.requiredReady(&state), labels.EXISTING);
}
