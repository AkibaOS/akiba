//! Exercise Real Typed World Compilation And Grouped Service State

const std = @import("std");

const catalog = @import("sdk").device.identity.catalog;
const compile = @import("pulse").world.policy.jobs;
const discovery = @import("tests").fast.ahci.discover;
const fixtures = @import("tests").fixtures.strings.bundle;
const lease = @import("sdk").device.lease;
const manifest = @import("shared").bundle.manifest.read;
const parse = @import("pulse").world.parse.supervision;
const pci = @import("sdk").device.identity.pci;
const Tier = @import("sdk").device.types.selector.Tier;
const policy = @import("pulse").supervision.plan.model;
const samples = @import("tests").fast.pulse.strings.policy;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Entry = @import("shared").device.types.inventory.Entry;

const ALLOCATOR = std.testing.allocator;
const CLASS = catalog.identity(.Block, &.{.{ .Tier = @intFromEnum(Tier.Compatible), .Key = pci.category(fixtures.AHCI_CLASS) }}).?;
const DISKS = [_]Entry{
    .{ .ID = 7, .Identity = CLASS, .Availability = .Available, .Assignment = .None, .OwnerID = 0 },
    .{ .ID = 8, .Identity = CLASS, .Availability = .Available, .Assignment = .None, .OwnerID = 0 },
};

pub fn grammar() !void {
    try std.testing.expectError(error.InvalidWorld, parse.parse(ALLOCATOR, samples.NUMERIC));
    try std.testing.expectError(error.InvalidPreference, parse.parse(ALLOCATOR, samples.MISSING_PREFERENCE));
    try std.testing.expectError(error.DuplicatePreference, parse.parse(ALLOCATOR, samples.REPEATED_PREFERENCE));
    try std.testing.expectError(error.DuplicateService, parse.parse(ALLOCATOR, samples.DUPLICATE_RULE));
    try std.testing.expectError(error.MissingDependency, parse.parse(ALLOCATOR, samples.MISSING_DEPENDENCY));
    try std.testing.expectError(error.DependencyCycle, parse.parse(ALLOCATOR, samples.CYCLE));
    try std.testing.checkAllAllocationFailures(ALLOCATOR, parseValid, .{});
}

pub fn ordering() !void {
    var forward = try parse.parse(ALLOCATOR, samples.STABLE_ORDER);
    defer forward.deinit();
    try std.testing.expectEqualSlices(usize, &.{ 0, 1, 2 }, forward.Order);
    var backward = try parse.parse(ALLOCATOR, samples.BACKWARD_ORDER);
    defer backward.deinit();
    try std.testing.expectEqualSlices(usize, &.{ 1, 2, 0 }, backward.Order);
}

fn parseValid(allocator: std.mem.Allocator) !void {
    var world = try parse.parse(allocator, samples.RULES);
    defer world.deinit();
    try std.testing.expectEqualStrings(samples.BLOCK, world.Rules[world.Order[0]].Name);
    try std.testing.expectEqualStrings(samples.READER, world.Rules[world.Order[1]].Name);
}

pub fn lifecycle() !void {
    var world = try parse.parse(ALLOCATOR, samples.RULES);
    defer world.deinit();
    const driver = try candidate(samples.PRIMARY, samples.DRIVER);
    const service = try candidate(samples.FILES, samples.SERVICE);
    var plan = try compile.make(ALLOCATOR, &world, &.{driver}, &.{service}, &DISKS, null);
    defer plan.deinit();
    try std.testing.expectEqual(@as(usize, 3), plan.Jobs.len);
    try std.testing.expectEqual(@as(?u64, 7), plan.Jobs[0].InstanceID);
    try std.testing.expectEqual(@as(?u64, 8), plan.Jobs[1].InstanceID);
    var model = try policy.init(ALLOCATOR, &plan);
    defer policy.deinit(&model);
    try policy.started(&model, 0, 10);
    try policy.ready(&model, 0);
    try policy.started(&model, 1, 11);
    try policy.ready(&model, 1);
    try policy.started(&model, 2, 12);
    try policy.ready(&model, 2);
    try std.testing.expect(policy.requiredReady(&model));
    try std.testing.expect(policy.died(&model, 10));
    try std.testing.expectEqual(@as(usize, 0), policy.next(&model).Start);
    try std.testing.expect(policy.requiredReady(&model));
    try std.testing.expect(policy.died(&model, 11));
    try std.testing.expectEqual(@as(usize, 2), policy.next(&model).Stop);
    try std.testing.expect(!policy.requiredReady(&model));
    policy.stopped(&model, 2);
    try policy.started(&model, 0, 13);
    try policy.ready(&model, 0);
    try std.testing.expect(policy.died(&model, 13));
    try std.testing.expectEqual(@as(usize, 1), policy.next(&model).Start);
}

pub fn removal() !void {
    var world = try parse.parse(ALLOCATOR, samples.RULES);
    defer world.deinit();
    const driver = try candidate(samples.PRIMARY, samples.DRIVER);
    const service = try candidate(samples.FILES, samples.SERVICE);
    var document = try compile.make(ALLOCATOR, &world, &.{driver}, &.{service}, &DISKS, null);
    defer document.deinit();
    var model = try policy.init(ALLOCATOR, &document);
    defer policy.deinit(&model);
    for (0..3) |index| {
        try policy.started(&model, index, 10 + index);
        try policy.ready(&model, index);
    }
    policy.remove(&model, 0);
    try std.testing.expectEqual(@as(usize, 0), policy.next(&model).Stop);
    policy.stopped(&model, 0);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&model)));
    try std.testing.expectEqual(@as(u64, 12), model.Services[2].ID);
    policy.remove(&model, 1);
    try std.testing.expectEqual(@as(usize, 2), policy.next(&model).Stop);
    policy.stopped(&model, 2);
    try std.testing.expectEqual(@as(usize, 1), policy.next(&model).Stop);
    policy.stopped(&model, 1);
    try std.testing.expectEqual(.Unavailable, model.Services[1].Stage);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&model)));
}

pub fn selection() !void {
    var automatic = try parse.parse(ALLOCATOR, samples.REQUIRED);
    defer automatic.deinit();
    var explicit = try parse.parse(ALLOCATOR, samples.PREFERRED);
    defer explicit.deinit();
    var optional = try parse.parse(ALLOCATOR, samples.OPTIONAL);
    defer optional.deinit();
    const primary = try candidate(samples.PRIMARY, samples.DRIVER);
    const alternate = try candidate(samples.ALTERNATE, samples.DRIVER);
    var wrong = try candidate(samples.ALTERNATE, samples.DRIVER);
    wrong.State.Description.Provider.?.Version += 1;
    var plan = try compile.make(ALLOCATOR, &automatic, &.{ primary, alternate }, &.{}, DISKS[0..1], null);
    defer plan.deinit();
    try std.testing.expectEqual(.Ambiguous, plan.Jobs[0].Admission.Refused);
    var incompatible = try compile.make(ALLOCATOR, &automatic, &.{wrong}, &.{}, DISKS[0..1], null);
    defer incompatible.deinit();
    try std.testing.expectEqual(.ProtocolMismatch, incompatible.Jobs[0].Admission.Refused);
    var unmatched = try compile.make(ALLOCATOR, &automatic, &.{try candidate(samples.FIRST_EXACT, fixtures.EXACT_PCI_DRIVER)}, &.{}, DISKS[0..1], null);
    defer unmatched.deinit();
    try std.testing.expectEqual(.NoCompatible, unmatched.Jobs[0].Admission.Refused);
    var unknown = DISKS[0];
    unknown.Identity.Facts[0].Key.Size = 0;
    try std.testing.expectError(error.InvalidInventory, compile.make(ALLOCATOR, &automatic, &.{primary}, &.{}, &.{unknown}, null));
    var selected = try compile.make(ALLOCATOR, &explicit, &.{ primary, alternate }, &.{}, DISKS[0..1], null);
    defer selected.deinit();
    try std.testing.expectEqualStrings(samples.ALTERNATE, selected.Jobs[0].Binary);
    var rejected = try compile.make(ALLOCATOR, &explicit, &.{ primary, wrong }, &.{}, DISKS[0..1], null);
    defer rejected.deinit();
    try std.testing.expectEqual(.PreferenceInvalid, rejected.Jobs[0].Admission.Refused);
    var unavailable = DISKS[0];
    unavailable.Availability = .Unavailable;
    var absent = try compile.make(ALLOCATOR, &optional, &.{primary}, &.{}, &.{unavailable}, null);
    defer absent.deinit();
    var model = try policy.init(ALLOCATOR, &absent);
    defer policy.deinit(&model);
    try std.testing.expectEqual(.NoDevice, absent.Jobs[0].Admission.Refused);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&model)));
    try std.testing.expect(policy.requiredReady(&model));
    var current = DISKS;
    current[0].Assignment = .Committed;
    var preserved = try compile.make(ALLOCATOR, &automatic, &.{primary}, &.{}, &current, 7);
    defer preserved.deinit();
    var early = try policy.init(ALLOCATOR, &preserved);
    defer policy.deinit(&early);
    try std.testing.expectEqual(.Present, std.meta.activeTag(preserved.Jobs[0].Admission));
    try std.testing.expectEqual(@as(usize, 1), policy.next(&early).Start);
    try std.testing.expect(policy.requiredReady(&early));
}

pub fn ranksMeasuredDevices() !void {
    const measured = try discovery.sameClassPair();
    var disks = DISKS;
    for (&disks, measured) |*disk, controller| disk.Identity = controller.Identity;
    const left = catalog.inspect(&disks[0].Identity).?;
    const right = catalog.inspect(&disks[1].Identity).?;
    const class = pci.category(fixtures.AHCI_CLASS);
    try std.testing.expectEqual(.Compatible, catalog.rank(left, &class).?.Tier);
    try std.testing.expectEqual(.Compatible, catalog.rank(right, &class).?.Tier);
    try std.testing.expect(catalog.rank(right, &left.Facts[0].Key) == null);
    var automatic = try parse.parse(ALLOCATOR, samples.REQUIRED);
    defer automatic.deinit();
    const generic = try candidate(samples.PRIMARY, samples.DRIVER);
    const alternate = try candidate(samples.ALTERNATE, samples.DRIVER);
    const first = try candidate(samples.FIRST_EXACT, fixtures.EXACT_PCI_DRIVER);
    const second = try candidate(samples.SECOND_EXACT, fixtures.SECOND_PCI_DRIVER);
    var exact = try compile.make(ALLOCATOR, &automatic, &.{ generic, alternate, second, first }, &.{}, &disks, null);
    defer exact.deinit();
    try std.testing.expectEqualStrings(samples.FIRST_EXACT, exact.Jobs[0].Binary);
    try std.testing.expectEqualStrings(samples.SECOND_EXACT, exact.Jobs[1].Binary);
    var fallback = try compile.make(ALLOCATOR, &automatic, &.{ first, generic }, &.{}, &disks, null);
    defer fallback.deinit();
    try std.testing.expectEqualStrings(samples.FIRST_EXACT, fallback.Jobs[0].Binary);
    try std.testing.expectEqualStrings(samples.PRIMARY, fallback.Jobs[1].Binary);
    const rival = try candidate(samples.SECOND_EXACT, fixtures.EXACT_PCI_DRIVER);
    var tied = try compile.make(ALLOCATOR, &automatic, &.{ first, generic, rival }, &.{}, &disks, null);
    defer tied.deinit();
    try std.testing.expectEqual(.Ambiguous, tied.Jobs[0].Admission.Refused);
    var explicit = try parse.parse(ALLOCATOR, samples.PREFERRED);
    defer explicit.deinit();
    var preferred = try compile.make(ALLOCATOR, &explicit, &.{ first, alternate, second }, &.{}, &disks, null);
    defer preferred.deinit();
    try std.testing.expectEqualStrings(samples.ALTERNATE, preferred.Jobs[0].Binary);
    try std.testing.expectEqualStrings(samples.ALTERNATE, preferred.Jobs[1].Binary);
}

pub fn ranksVariants() !void {
    const measured = try discovery.variantPair();
    var disks = DISKS;
    for (&disks, measured) |*disk, controller| disk.Identity = controller.Identity;
    var automatic = try parse.parse(ALLOCATOR, samples.REQUIRED);
    defer automatic.deinit();
    const candidates = [_]Candidate{
        try candidate(samples.BOARD, samples.BOARD_DRIVER),
        try candidate(samples.REVISION, samples.REVISION_DRIVER),
        try candidate(samples.BOARD_REVISION, samples.BOARD_REVISION_DRIVER),
        try candidate(samples.FIRST_EXACT, fixtures.EXACT_PCI_DRIVER),
        try candidate(samples.PRIMARY, samples.DRIVER),
    };
    var ranked = try compile.make(ALLOCATOR, &automatic, &candidates, &.{}, &disks, null);
    defer ranked.deinit();
    try std.testing.expectEqualStrings(samples.BOARD_REVISION, ranked.Jobs[0].Binary);
    try std.testing.expectEqualStrings(samples.REVISION, ranked.Jobs[1].Binary);
    const ordinary = try discovery.sameClassPair();
    disks[0].Identity = ordinary[0].Identity;
    var fallback = try compile.make(ALLOCATOR, &automatic, &candidates, &.{}, disks[0..1], null);
    defer fallback.deinit();
    try std.testing.expectEqualStrings(samples.FIRST_EXACT, fallback.Jobs[0].Binary);
}

pub fn topology() !void {
    var world = try parse.parse(ALLOCATOR, samples.REQUIRED);
    defer world.deinit();
    var parent = DISKS[0];
    parent.Role = .Topology;
    var endpoint = DISKS[1];
    endpoint.ParentID = parent.ID;
    const driver = try candidate(samples.PRIMARY, samples.DRIVER);
    var plan = try compile.make(ALLOCATOR, &world, &.{driver}, &.{}, &.{ parent, endpoint }, null);
    defer plan.deinit();
    try std.testing.expectEqual(@as(usize, 1), plan.Jobs.len);
    try std.testing.expectEqual(@as(?u64, endpoint.ID), plan.Jobs[0].InstanceID);
    try std.testing.expectEqual(.Automatic, plan.Jobs[0].Selection);
    try std.testing.expectEqual(.Compatible, plan.Jobs[0].Rank.?.Tier);
    try std.testing.expectError(error.InvalidInventory, compile.make(ALLOCATOR, &world, &.{driver}, &.{}, &.{endpoint}, null));
    parent.Assignment = .Committed;
    try std.testing.expectError(error.InvalidInventory, compile.make(ALLOCATOR, &world, &.{driver}, &.{}, &.{ parent, endpoint }, null));
}

pub fn rejectCliService() !void {
    var world = try parse.parse(ALLOCATOR, samples.ONLY_SERVICE);
    defer world.deinit();
    const cli: Candidate = .{ .Identity = samples.FILES, .State = .{ .Description = .{ .Type = .Cli } } };
    var compiled = try compile.make(ALLOCATOR, &world, &.{}, &.{cli}, &.{}, null);
    defer compiled.deinit();
    try std.testing.expectEqual(.ServiceUnavailable, compiled.Jobs[0].Admission.Refused);
    var state = try policy.init(ALLOCATOR, &compiled);
    defer policy.deinit(&state);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&state)));
    try std.testing.expect(!policy.requiredReady(&state));
}

pub fn bootLoss() !void {
    var world = try parse.parse(ALLOCATOR, samples.RESTARTING);
    defer world.deinit();
    var boot = DISKS[0];
    boot.Assignment = .Committed;
    var compiled = try compile.make(ALLOCATOR, &world, &.{}, &.{}, &.{boot}, boot.ID);
    defer compiled.deinit();
    var state = try policy.init(ALLOCATOR, &compiled);
    defer policy.deinit(&state);
    try std.testing.expect(policy.requiredReady(&state));
    policy.retirePresent(&state, boot.ID, false);
    try std.testing.expect(!policy.requiredReady(&state));
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&state)));
    try std.testing.expectEqual(@as(u64, 0), state.Services[0].Starts);
}

fn candidate(identity: []const u8, bytes: []const u8) !Candidate {
    var description = try manifest.parse(ALLOCATOR, bytes);
    if (description.Type == .Driver) description.Provider = lease.offer(.Block);
    return .{ .Identity = identity, .State = .{ .Description = description } };
}
