//! Prove An Installed Linked Main Can Return Before Its Sibling

const std = @import("std");

const completion = @import("tests").guest.completion.support;
const copy = @import("mirai").user.copy.transfer;
const harness = @import("tests").guest.postman.harness;
const inputs = @import("tests").fixtures.constants.linked;
const kata = @import("mirai").kata;
const labels = @import("tests").fixtures.strings.weaver;
const letters = @import("shared").launch.constants.service.postman;
const locations = @import("tests").guest.constants.postman.transport;
const outcomes = @import("tests").guest.constants.completion.outcomes;
const record = @import("tests").guest.ahci.record;
const request = @import("shared").launch.service.request;
const sensei = @import("mirai").sensei;
const thread = @import("mirai").thread;
const timing = @import("tests").fixtures.constants.service;
const verify = @import("tests").guest.support.verify;

const Call = @import("sdk").postman.types.call.Call;
const Thread = thread.types.thread.Thread;

pub fn prove(server: u64) !void {
    var client = try harness.create();
    defer harness.dispose(client.ID);
    var message: [locations.OUTPUT_BYTES]u8 = undefined;
    const payload = request.encode(&message, labels.ORDINARY_IDENTITY, &.{}) orelse return error.InvalidFixture;
    try harness.input(&client, payload);
    const descriptor: Call = .{
        .Destination = server,
        .Type = letters.LAUNCH,
        .Request = client.Data + locations.INPUT_OFFSET,
        .RequestLength = payload.len,
        .Reply = client.Data + locations.TICKET_OFFSET,
        .ReplyCapacity = @sizeOf(u64),
        .Metadata = client.Data + locations.HEADER_OFFSET,
    };
    try copy.write(client.Owner, client.Data + locations.CALL_OFFSET, std.mem.asBytes(&descriptor));
    var wait = completion.operation(&client, outcomes.WAIT);
    wait.First = .{ .Indirect = descriptor.Reply };
    var collect = completion.operation(&client, outcomes.COLLECT);
    collect.First = wait.First;
    try harness.install(&client, &.{ harness.call(&client), harness.call(&client), wait, collect });
    try harness.start(&client);
    try harness.waitTimedStep(&client, 1, timing.TIMEOUT_TICKS);
    const launched = try harness.header(&client);
    verify.require(try harness.resultIs(&client, 1, .Success, @sizeOf(u64)) and launched.Sender == server and
        launched.Type == letters.STARTED and launched.Length == @sizeOf(u64) and launched.ReplyTicket == 0, labels.ORDINARY_INSTALLED);
    var child: u64 = 0;
    try copy.read(client.Owner, std.mem.asBytes(&child), descriptor.Reply);
    defer completion.dispose(child);
    const owner = kata.state.findByID(child) orelse return error.InvalidFixture;
    if (owner.LiveThreadCount != 1 or kata.completion.storage.ownerOf(child) != client.ID or
        !try record.exact(owner, client.ID, labels.ORDINARY_IDENTITY, 0)) return error.InvalidFixture;
    var sibling = try harness.attach(.{ .Owner = owner, .ID = child, .Code = inputs.SIBLING_CODE, .Data = inputs.SIBLING_DATA, .Stack = inputs.SIBLING_STACK });
    try harness.install(&sibling, &.{.{ .Service = .Query }});
    try harness.start(&sibling);
    try harness.waitStep(&sibling, 1);
    try harness.descriptorFor(&client, child, inputs.RELEASE, 0, @sizeOf(u64));
    try harness.advance(&client, 1);
    try harness.waitTimedStep(&client, 2, timing.TIMEOUT_TICKS);
    const returning = try harness.header(&client);
    var value: u64 = 0;
    try copy.read(client.Owner, std.mem.asBytes(&value), client.Data + locations.OUTPUT_OFFSET);
    if (!try harness.resultIs(&client, 2, .Success, @sizeOf(u64)) or returning.Sender != child or
        returning.Type != inputs.RETURNING or returning.Length != @sizeOf(u64) or value != inputs.VALUE) return error.InvalidFixture;
    try observeRemaining(child, sibling.Target orelse return error.InvalidFixture);
    try harness.advance(&client, 2);
    try harness.waitBlocked(&client);
    try harness.advance(&sibling, 1);
    try harness.waitTimedStep(&client, 3, timing.TIMEOUT_TICKS);
    const observed = try completion.record(&client);
    if (!try harness.resultIs(&client, 3, .Success, outcomes.RECORD_BYTES) or observed.Kind != outcomes.COMPLETED or observed.Result != 0)
        return error.InvalidFixture;
    try harness.advance(&client, 3);
    try harness.waitStep(&client, 4);
    const collected = try completion.record(&client);
    verify.require(try harness.resultIs(&client, 4, .Success, outcomes.RECORD_BYTES) and std.meta.eql(observed, collected) and
        kata.completion.storage.ownerOf(child) == null, labels.ORDINARY_SIBLING);
    try harness.advance(&client, 4);
}

fn observeRemaining(child: u64, sibling: *const Thread) !void {
    const deadline = sensei.state.getState().Ticks + timing.TIMEOUT_TICKS;
    while (sensei.state.getState().Ticks < deadline) {
        const owner = kata.state.findByID(child) orelse return error.InvalidFixture;
        if (owner.LiveThreadCount == 1 and owner.State != .Dead and thread.state.firstFor(owner) == sibling) return;
        try sensei.run.yield();
    }
    return error.InvalidFixture;
}
