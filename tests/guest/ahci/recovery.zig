//! Observe Abnormal Driver Completion And A Fresh Keyboard Assignment

const std = @import("std");

const binding = @import("sdk").device.constants.messages;
const completion = @import("tests").guest.completion.support;
const copy = @import("mirai").user.copy.transfer;
const harness = @import("tests").guest.postman.harness;
const instances = @import("mirai").device.instance.registry;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.drivers.input;
const locations = @import("tests").guest.constants.postman.transport;
const outcomes = @import("tests").guest.constants.completion.outcomes;
const ports = @import("mirai").drivers.constants.keyboard.ports;
const protocol = @import("tests").guest.constants.ahci.recovery;
const record = @import("tests").guest.ahci.record;
const sensei = @import("mirai").sensei;
const timing = @import("tests").fixtures.constants.service;
const verify = @import("tests").guest.support.verify;

const Actor = @import("tests").guest.types.postman.fixtures.Actor;
const Offer = @import("sdk").device.types.offer.Offer;
const WitnessError = @import("tests").guest.errors.ahci.witness.WitnessError;

pub fn replacement(supervisor: u64, previous: u64, handle: u64) !u64 {
    const device = instances.find(.Keyboard, ports.IRQ) orelse return WitnessError.KeyboardDriverMissing;
    const deadline = sensei.state.getState().Ticks + timing.RECOVERY_TICKS;
    while (sensei.state.getState().Ticks < deadline) {
        if (instances.assignedOwner(device)) |owner| {
            if (owner.ID != previous) {
                const fresh = instances.handleFor(owner) orelse return WitnessError.KeyboardDriverMissing;
                if (fresh == handle or instances.resolve(owner, handle) != null or kata.completion.storage.ownerOf(owner.ID) != supervisor)
                    return WitnessError.InvalidKeyboardEvent;
                return owner.ID;
            }
        }
        try sensei.run.yield();
    }
    return WitnessError.KeyboardDriverMissing;
}

pub fn abnormal(client: *const Actor, driver: u64) !void {
    const owner = kata.state.findByID(driver) orelse return WitnessError.KeyboardDriverMissing;
    const handle = instances.handleFor(owner) orelse return WitnessError.KeyboardDriverMissing;
    if (!try record.exact(owner, client.ID, labels.ALTERNATE, 0)) return WitnessError.InvalidKeyboardEvent;
    var controller = try harness.attach(.{
        .Owner = client.Owner,
        .ID = client.ID,
        .Code = protocol.CODE,
        .Data = protocol.DATA,
        .Stack = protocol.STACK,
    });
    try harness.install(&controller, &.{ harness.call(&controller), harness.call(&controller) });
    try harness.descriptorFor(&controller, driver, binding.QUERY, 0, @sizeOf(Offer));
    try harness.start(&controller);
    try harness.waitTimedStep(&controller, 1, timing.TIMEOUT_TICKS);
    const ready = try harness.header(&controller);
    if (!try harness.resultIs(&controller, 1, .Success, @sizeOf(Offer)) or ready.Sender != driver or
        ready.Type != binding.OFFER or ready.Length != @sizeOf(Offer) or ready.ReplyTicket != 0) return WitnessError.InvalidKeyboardEvent;
    var offer: Offer = undefined;
    try copy.read(controller.Owner, std.mem.asBytes(&offer), controller.Data + locations.OUTPUT_OFFSET);
    if (offer.Interface != 0 or offer.Version != 1) return WitnessError.InvalidKeyboardEvent;
    var observer = try harness.create();
    defer harness.dispose(observer.ID);
    try completion.identify(&observer, driver);
    try harness.install(&observer, &.{completion.operation(&observer, outcomes.WAIT)});
    try harness.start(&observer);
    try harness.waitBlocked(&observer);
    try harness.descriptorFor(&controller, driver, protocol.FAILURE, 0, 0);
    try harness.advance(&controller, 1);
    try harness.waitTimedStep(&controller, 2, timing.TIMEOUT_TICKS);
    const reply = try harness.header(&controller);
    const acknowledged = try harness.resultIs(&controller, 2, .Success, 0) and reply.Sender == driver and reply.Type == protocol.ACKNOWLEDGED;
    try harness.advance(&controller, 2);
    try harness.waitTimedStep(&observer, 1, timing.TIMEOUT_TICKS);
    const outcome = try completion.record(&observer);
    const abnormal_exit = try harness.resultIs(&observer, 1, .Success, outcomes.RECORD_BYTES) and outcome.Kind == outcomes.EXITED and outcome.Result == protocol.EXIT_RESULT;
    try harness.advance(&observer, 1);
    const recovered = try replacement(client.ID, driver, handle);
    const successor = kata.state.findByID(recovered) orelse return WitnessError.KeyboardDriverMissing;
    verify.require(acknowledged and abnormal_exit and try record.exact(successor, client.ID, labels.ALTERNATE, 0), labels.ALTERNATE_RECOVERED);
}
