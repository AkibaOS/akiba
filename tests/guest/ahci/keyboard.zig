//! Read Real Installed Keyboard Events Through Its Postman Inbox

const std = @import("std");

const challenge = @import("tests").phase.constants.input;
const binding = @import("sdk").device.constants.messages;
const copy = @import("mirai").user.copy.transfer;
const fixture = @import("tests").guest.constants.ahci.fixture;
const harness = @import("tests").guest.postman.harness;
const inputwire = @import("tests").phase.strings.input;
const instances = @import("mirai").device.instance.registry;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.drivers.input;
const locations = @import("tests").guest.constants.postman.transport;
const print = @import("mirai").boot.sequence.print;
const protocol = @import("shared").keyboard.constants.postman;
const record = @import("tests").guest.ahci.record;
const recovery = @import("tests").guest.ahci.recovery;
const service = @import("shared").pulse.constants.supervision.protocol;
const timing = @import("tests").fixtures.constants.service;
const verify = @import("tests").guest.support.verify;

const Actor = @import("tests").guest.types.postman.fixtures.Actor;
const Event = @import("shared").keyboard.types.event.Event;
const Offer = @import("sdk").device.types.offer.Offer;
const WitnessError = @import("tests").guest.errors.ahci.witness.WitnessError;

pub fn prove(pulse: u64, keyboard: u64) !void {
    const owner = kata.state.findByID(pulse) orelse return WitnessError.KeyboardDriverMissing;
    const driver = kata.state.findByID(keyboard) orelse return WitnessError.KeyboardDriverMissing;
    const alternate = try record.exact(driver, pulse, labels.ALTERNATE, 0);
    if (alternate) verify.require(kata.completion.storage.ownerOf(keyboard) == pulse, labels.ALTERNATE_SELECTED);
    var client = try harness.attach(.{
        .Owner = owner,
        .ID = pulse,
        .Code = fixture.KEYBOARD_CODE,
        .Data = fixture.KEYBOARD_DATA,
        .Stack = fixture.KEYBOARD_STACK,
    });
    try harness.install(&client, &([_]@TypeOf(harness.call(&client)){harness.call(&client)} ** (challenge.EVENT_COUNT + 3)));
    try harness.descriptorFor(&client, keyboard, binding.QUERY, 0, @sizeOf(Offer));
    try harness.start(&client);
    try harness.waitTimedStep(&client, 1, timing.TIMEOUT_TICKS);
    const reply = try harness.header(&client);
    const valid = try harness.resultIs(&client, 1, .Success, @sizeOf(Offer)) and reply.Sender == keyboard and
        reply.Type == binding.OFFER and reply.Length == @sizeOf(Offer) and reply.ReplyTicket == 0;
    var offer: Offer = undefined;
    if (valid) try copy.read(owner, std.mem.asBytes(&offer), client.Data + locations.OUTPUT_OFFSET);
    verify.require(valid and offer.Interface == 0 and offer.Version == 1, labels.KEYBOARD_OFFER);
    try harness.descriptorFor(&client, keyboard, protocol.READ, 0, @sizeOf(Event));
    try harness.advance(&client, 1);
    for (2..challenge.EVENT_COUNT + 2) |step| {
        try harness.waitStep(&client, step);
        const header = try harness.header(&client);
        if (!try harness.resultIs(&client, step, .Success, @sizeOf(Event)) or header.Sender != keyboard or
            header.Type != protocol.EVENT or header.Length != @sizeOf(Event) or header.ReplyTicket != 0) return WitnessError.InvalidKeyboardEvent;
        var event: Event = undefined;
        try copy.read(owner, std.mem.asBytes(&event), client.Data + locations.OUTPUT_OFFSET);
        if (event.Reserved != 0 or @as(u8, @bitCast(event.Modifiers)) != 0) return WitnessError.InvalidKeyboardEvent;
        print.log(inputwire.EVENT_LINE, .{ @intFromEnum(event.Kind), event.Value });
        try harness.advance(&client, step);
    }
    const final = challenge.EVENT_COUNT + 2;
    try harness.waitStep(&client, final);
    const empty = try harness.header(&client);
    verify.require(try harness.resultIs(&client, final, .Success, 0) and empty.Sender == keyboard and
        empty.Type == protocol.EMPTY and empty.Length == 0 and empty.ReplyTicket == 0, labels.NORMALIZED);
    const rebound = try rebind(&client, keyboard, final);
    if (alternate) try recovery.abnormal(&client, rebound);
}

fn rebind(client: *const Actor, keyboard: u64, final: u64) !u64 {
    const original = kata.state.findByID(keyboard) orelse return WitnessError.KeyboardDriverMissing;
    const handle = instances.handleFor(original) orelse return WitnessError.KeyboardDriverMissing;
    try harness.descriptorFor(client, keyboard, service.SERVICE_STOP, 0, 0);
    try harness.advance(client, final);
    try harness.waitTimedStep(client, final + 1, timing.TIMEOUT_TICKS);
    const stopped = try harness.header(client);
    const replied = try harness.resultIs(client, @intCast(final + 1), .Success, 0) and stopped.Sender == keyboard and stopped.Type == service.SERVICE_STOPPED;
    try harness.advance(client, final + 1);
    const next = try recovery.replacement(client.ID, keyboard, handle);
    verify.require(replied, labels.REBOUND_DRIVER);
    return next;
}
