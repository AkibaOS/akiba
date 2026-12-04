//! Pulse World And Supervision Regressions

const std = @import("std");

const driver = @import("pulse").supervision.client.driver;
const jobs = @import("pulse").world.policy.jobs;
const lease = @import("sdk").device.lease;
const memory = @import("tests").fast.pulse.memory;
const policy = @import("pulse").supervision.plan.model;
const samples = @import("tests").fast.pulse.strings.world;
const typed = @import("tests").fast.pulse.typed;
const world = @import("pulse").world.parse.supervision;

const Document = @import("pulse").world.types.parse.document.Document;
const Header = @import("sdk").postman.types.letter.Header;
const Offer = @import("sdk").device.types.offer.Offer;

const ALLOCATOR = std.testing.allocator;

test "supervisor ordering preserves declaration sweeps while honoring dependencies" {
    try typed.ordering();
}

test "typed World refuses unbound preferences and invalid rule graphs" {
    try typed.grammar();
}

test "a provider remains ready until its last device fails and restarts stay per instance" {
    try typed.lifecycle();
}

test "device removal preserves live alternatives and stops dependents ahead of the last provider" {
    try typed.removal();
}

test "typed provider selection refuses ambiguous and incompatible choices without relaunching boot storage" {
    try typed.selection();
}

test "same-class PCI devices select their exact drivers before a generic match" {
    try typed.ranksMeasuredDevices();
}

test "PCI subsystem and revision read from hardware outrank a model fallback" {
    try typed.ranksVariants();
}

test "only endpoints enter driver selection and every non-root node names a reported parent" {
    try typed.topology();
}

test "driver readiness refuses a generic or mismatched offer" {
    const correct = lease.offer(.Display);
    const reply: Header = .{ .Sender = 7, .Type = 0x445256000002, .Length = @sizeOf(Offer), .ReplyTicket = 0 };
    try std.testing.expect(driver.accepts(7, .Display, .{ .Value = @sizeOf(Offer) }, &reply, &correct));
    try std.testing.expect(!driver.accepts(8, .Display, .{ .Value = @sizeOf(Offer) }, &reply, &correct));
    try std.testing.expect(!driver.accepts(7, .Block, .{ .Value = @sizeOf(Offer) }, &reply, &correct));
    const wrong: Offer = .{ .Interface = correct.Interface, .Version = correct.Version + 1 };
    try std.testing.expect(!driver.accepts(7, .Display, .{ .Value = @sizeOf(Offer) }, &reply, &wrong));
    var generic = reply;
    generic.Type = 0x50554c530005;
    generic.Length = 0;
    try std.testing.expect(!driver.accepts(7, .Display, .{}, &generic, &correct));
}

test "Persona scratch memory reuses a freed tail without requiring new mapped pages" {
    try memory.reusesFreedTail();
}

test "Pulse reads the World dialect and orders jobs only after full validation" {
    var result = try makeDocument(ALLOCATOR, samples.VALID);
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 2), result.Jobs.len);
    try std.testing.expectEqualStrings(samples.PROVIDER, result.Jobs[0].Name);
    try std.testing.expectEqualStrings(samples.BINARY, result.Jobs[0].Binary);
    try std.testing.expectEqualStrings(samples.PROVIDER, result.Jobs[0].Parameters);
    try std.testing.expectEqual(@as(u64, 1), result.Jobs[0].Restarts);
    try std.testing.expect(result.Jobs[0].Enabled);
    try std.testing.expect(!result.Jobs[0].Required and result.Jobs[0].Controller);
    try std.testing.expectEqualStrings(samples.CONSUMER, result.Jobs[1].Name);
    try std.testing.expectEqualStrings(samples.PROVIDER, result.Jobs[1].After[0]);
}

test "Pulse rejects positional values after properties and prefixed keyword aliases" {
    try std.testing.expectError(error.InvalidWorld, world.parse(ALLOCATOR, samples.POSITION));
    try std.testing.expectError(error.InvalidWorld, world.parse(ALLOCATOR, samples.KEYWORD));
    try std.testing.expectError(error.InvalidWorld, world.parse(ALLOCATOR, samples.UNFINISHED));
}

test "Pulse refuses duplicate services and missing or cyclic dependencies before launch" {
    try std.testing.expectError(error.DuplicateService, world.parse(ALLOCATOR, samples.DUPLICATE));
    try std.testing.expectError(error.MissingDependency, world.parse(ALLOCATOR, samples.MISSING));
    try std.testing.expectError(error.DependencyCycle, world.parse(ALLOCATOR, samples.CYCLE));
}

test "Pulse accepts multiline raw strings, comments, omission and line continuations" {
    var result = try makeDocument(ALLOCATOR, samples.MULTILINE);
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.Jobs.len);
    try std.testing.expect(result.Jobs[0].Enabled);
    try std.testing.expectEqual(@as(u64, 1), result.Jobs[0].Restarts);
    try std.testing.expectEqualStrings(samples.MULTILINE_VALUE, result.Jobs[0].Parameters);
    try std.testing.expectError(error.InvalidWorld, world.parse(ALLOCATOR, samples.ADJACENT));
}

test "Pulse recognizes World Unicode whitespace, line boundaries and the optional BOM" {
    var result = try makeDocument(ALLOCATOR, samples.UNICODE_SPACE);
    defer result.deinit();
    try std.testing.expectEqual(@as(usize, 1), result.Jobs.len);
    try std.testing.expectEqualStrings(samples.PROVIDER, result.Jobs[0].Name);
}

test "Pulse releases every partially parsed World allocation on refusal" {
    try std.testing.checkAllAllocationFailures(ALLOCATOR, validDocument, .{});
}

test "Pulse waits for readiness, stops dependents and applies the configured restart budget" {
    var document = try makeDocument(ALLOCATOR, samples.VALID);
    defer document.deinit();
    var state = try policy.init(ALLOCATOR, &document);
    defer policy.deinit(&state);
    try std.testing.expectEqual(.Start, std.meta.activeTag(policy.next(&state)));
    try policy.started(&state, 0, 10);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&state)));
    try policy.ready(&state, 0);
    try std.testing.expectEqual(@as(usize, 1), policy.next(&state).Start);
    try policy.started(&state, 1, 11);
    try policy.ready(&state, 1);
    try std.testing.expect(policy.died(&state, 10));
    try std.testing.expectEqual(@as(usize, 1), policy.next(&state).Stop);
    policy.stopped(&state, 1);
    try std.testing.expectEqual(@as(usize, 0), policy.next(&state).Start);
    try policy.started(&state, 0, 12);
    try policy.ready(&state, 0);
    try std.testing.expectEqual(@as(usize, 1), policy.next(&state).Start);
    try policy.started(&state, 1, 13);
    try policy.ready(&state, 1);
    try std.testing.expect(policy.died(&state, 12));
    policy.stopped(&state, policy.next(&state).Stop);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&state)));
}

test "Pulse inhibits all restarts before stopping services in reverse dependency order" {
    var document = try makeDocument(ALLOCATOR, samples.VALID);
    defer document.deinit();
    var state = try policy.init(ALLOCATOR, &document);
    defer policy.deinit(&state);
    try policy.started(&state, 0, 10);
    try policy.ready(&state, 0);
    try policy.started(&state, 1, 11);
    try policy.ready(&state, 1);
    policy.shutdown(&state);
    try std.testing.expectEqual(@as(usize, 1), policy.next(&state).Stop);
    policy.stopped(&state, 1);
    try std.testing.expectEqual(@as(usize, 0), policy.next(&state).Stop);
    policy.stopped(&state, 0);
    try std.testing.expectEqual(.Idle, std.meta.activeTag(policy.next(&state)));
    try std.testing.expect(state.Stopping);
}

test "a World service refuses an installed CLI with the requested identity" {
    try typed.rejectCliService();
}

test "the confirmed boot provider is not restarted through the installed catalog" {
    try typed.bootLoss();
}

fn validDocument(allocator: std.mem.Allocator) !void {
    var result = try makeDocument(allocator, samples.VALID);
    defer result.deinit();
}

fn makeDocument(allocator: std.mem.Allocator, bytes: []const u8) !Document {
    var parsed = try world.parse(allocator, bytes);
    defer parsed.deinit();
    return jobs.make(allocator, &parsed, &.{}, &.{.{ .Identity = samples.BINARY, .State = .{ .Description = .{ .Type = .Service } } }}, &.{}, null);
}
