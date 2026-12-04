//! Prove The Installed Pulse Runs As The First Persona Kata

const std = @import("std");

const afs = @import("mirai").bootstrap.storage.afs;
const authority = @import("mirai").bootstrap.storage.provider;
const bundle = @import("tests").guest.ahci.bundle;
const completion = @import("tests").guest.completion.support;
const display = @import("tests").guest.ahci.display;
const drive = @import("tests").guest.support.drive;
const events = @import("tests").fixtures.constants.service;
const exchange_limits = @import("tests").guest.constants.postman.transport;
const fixture = @import("tests").guest.constants.ahci.fixture;
const guard = @import("asm").interrupts.guard;
const halt = @import("asm").cpu.halt;
const handoff = @import("mirai").bootstrap.storage.handoff;
const harness = @import("tests").guest.postman.harness;
const input = @import("tests").guest.drivers.input;
const installed = @import("tests").guest.ahci.weaver;
const instances = @import("mirai").device.instance.registry;
const inventory = @import("tests").guest.ahci.inventory;
const inventory_limits = @import("shared").device.constants.inventory;
const kata = @import("mirai").kata;
const keyboard = @import("tests").guest.ahci.keyboard;
const launch = @import("mirai").bootstrap.pulse.launch;
const locators = @import("mirai").device.constants.instance.limits;
const ordinary = @import("tests").guest.ahci.ordinary;
const policy = @import("tests").guest.ahci.policy;
const policy_labels = @import("tests").guest.strings.ahci.policy;
const ports = @import("mirai").drivers.constants.keyboard.ports;
const postman = @import("mirai").postman;
const record = @import("tests").guest.ahci.record;
const serial = @import("mirai").drivers.serial.write;
const sensei = @import("mirai").sensei;
const status = @import("shared").pulse.constants.status;
const storage = @import("tests").guest.ahci.storage;
const supervisor = @import("tests").guest.ahci.supervisor;
const thread = @import("mirai").thread;
const verify = @import("tests").guest.support.verify;
const weaver = @import("mirai").bootstrap.weaver.handoff;

const Actor = @import("tests").guest.types.postman.fixtures.Actor;
const Context = @import("tests").guest.types.ahci.pulse.Context;
const Entry = @import("shared").device.types.inventory.Entry;
const Kata = @import("mirai").kata.types.kata.Kata;
const Kind = @import("shared").device.types.instance.Kind;
const Operation = @import("shared").pulse.types.boot.control.Operation;
const Prepared = @import("mirai").bootstrap.types.image.preparation.Prepared;
const PulseError = @import("mirai").bootstrap.errors.pulse.launch.PulseError;
const Volume = @import("shared").boot.types.volume.Volume;
const WitnessError = @import("tests").guest.errors.ahci.witness.WitnessError;

pub fn prove(volume: Volume) !bool {
    var detected: [inventory_limits.MAX_INSTANCES]Entry = undefined;
    const initial = try policy.capture(&detected);
    const pulse = try launch.start(volume);
    const watchdog = sensei.state.getState().Ticks + events.JOBS * 2 * events.TIMEOUT_TICKS;
    while (weaver.startupState(pulse.ID) == null) {
        if (sensei.state.getState().Ticks >= watchdog) return WitnessError.ServiceStartupDeadline;
        try sensei.run.yield();
        if (weaver.startupState(pulse.ID) == null) halt.waitForInterrupt();
    }
    drive.run();
    if (kata.state.first() != pulse.Owner or !waiting(pulse) or !weaver.readyFor(pulse.ID)) return false;
    const resident = kata.state.next(pulse.Owner) orelse return false;
    const driver = kata.state.next(resident) orelse return false;
    const files = kata.state.next(driver) orelse return false;
    if (pulse.Owner.CanProvision or !resident.CanProvision or driver.CanProvision or files.CanProvision or
        !authority.readyFor(pulse.ID, driver.ID) or !afs.readyFor(pulse.ID, files.ID)) return false;
    try record.prove(pulse.Owner, resident, driver, files);
    var child = kata.state.next(files);
    while (child) |owner| : (child = kata.state.next(owner)) {
        if (owner.CanProvision or kata.completion.storage.ownerOf(owner.ID) != pulse.ID) return false;
    }
    const disk = handoff.forPulse(pulse.Owner) orelse return false;
    const address: u16 = @bitCast(disk.Location.Address);
    if (address != fixture.RELOCATED_ADDRESS or disk.Location.Port != fixture.BOOT_PORT or
        !std.meta.eql(disk.Volume, volume) or handoff.forPulse(resident) != null) return false;
    if (launch.start(volume)) |_| {
        return false;
    } else |failure| {
        if (failure != PulseError.NotFirstKata) return failure;
    }

    const ready = weaver.startupFinished(pulse.ID);
    if (ready) try adoptedCompletion(pulse);
    const keyboard_id = if (ready) actual: {
        const owner = deviceOwner(.Keyboard, ports.IRQ) orelse return WitnessError.KeyboardDriverMissing;
        const target = thread.state.firstFor(owner) orelse return WitnessError.KeyboardDriverMissing;
        if (target.Mode != .Persona or kata.completion.storage.ownerOf(owner.ID) != pulse.ID) return WitnessError.KeyboardDriverMissing;
        input.run();
        break :actual owner.ID;
    } else 0;
    const display_id = if (ready) actual: {
        const owner = deviceOwner(.Framebuffer, locators.FIRMWARE_SURFACE) orelse return WitnessError.DisplayDriverMissing;
        const target = thread.state.firstFor(owner) orelse return WitnessError.DisplayDriverMissing;
        if (target.Mode != .Persona or kata.completion.storage.ownerOf(owner.ID) != pulse.ID) return WitnessError.DisplayDriverMissing;
        break :actual owner.ID;
    } else 0;
    var context: Context = .{ .PulseID = pulse.ID, .WeaverID = resident.ID, .DiskID = driver.ID, .AfsID = files.ID, .KeyboardID = keyboard_id, .DisplayID = display_id, .Startup = ready, .InitialInventory = initial };
    const owner = try kata.create.create();
    const identifier = owner.ID;
    defer harness.dispose(identifier);
    try sensei.control.start(try thread.create.create(owner, monitor, &context));
    drive.run();
    const outcome = context.Outcome orelse return WitnessError.PulseProbeDidNotRun;
    return (try outcome) and waiting(pulse);
}

fn adoptedCompletion(pulse: Prepared) !void {
    var sponsor = try harness.create();
    defer harness.dispose(sponsor.ID);
    try harness.install(&sponsor, &.{harness.receive(&sponsor, exchange_limits.OUTPUT_BYTES)});
    try harness.start(&sponsor);
    try harness.waitBlocked(&sponsor);
    var launcher = try harness.child(&sponsor);
    defer completion.dispose(launcher.ID);
    try harness.install(&launcher, &.{harness.receive(&launcher, exchange_limits.OUTPUT_BYTES)});
    try harness.start(&launcher);
    try harness.waitBlocked(&launcher);
    const orphan = try completion.finished(launcher.Owner);
    try completion.reclaimed(orphan.ID);
    try harness.check(waiting(pulse) and kata.completion.storage.ownerOf(orphan.ID) == launcher.ID and
        kata.completion.storage.ownerOf(launcher.ID) == sponsor.ID);
    const notified = try observedAdoption(pulse, launcher.Owner, orphan.ID);
    drive.run();
    verify.require(notified and kata.completion.storage.ownerOf(orphan.ID) == null and waiting(pulse), policy_labels.ADOPTED_WAKE);
}

fn observedAdoption(pulse: Prepared, launcher: *Kata, child: u64) !bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    try kata.finish.terminate(launcher, .Completed);
    return pulse.Thread.Status == .Ready and kata.completion.storage.readyFor(pulse.ID) == child;
}

pub fn proveStartupRollback(volume: Volume, required_job: bool) !bool {
    const pulse = try launch.start(volume);
    const watchdog = sensei.state.getState().Ticks + events.JOBS * 2 * events.TIMEOUT_TICKS;
    while (weaver.startupState(pulse.ID) == null) {
        if (sensei.state.getState().Ticks >= watchdog) return WitnessError.ServiceStartupDeadline;
        try sensei.run.yield();
        if (weaver.startupState(pulse.ID) == null) halt.waitForInterrupt();
    }
    const result = weaver.startupState(pulse.ID).?;
    const marker = try kata.create.create();
    const admitted = marker.ID - pulse.ID - 1;
    try kata.destroy.destroy(marker);
    const expected = if (required_job) fixture.ROLLBACK_JOB_CHILDREN else fixture.ROLLBACK_CORE_CHILDREN;
    const remaining = childCount(pulse.Owner);
    const uncollected = kata.completion.storage.readyFor(pulse.ID) orelse 0;
    const resident = weaver.readyFor(pulse.ID);
    const disk = authority.readyDriver(pulse.ID) orelse 0;
    const files = afs.ready(pulse.ID);
    const keyboard_bound = deviceOwner(.Keyboard, ports.IRQ) != null;
    const outcome: u64 = if (result == .Failed) @intFromEnum(result.Failed) else std.math.maxInt(u64);
    serial.printf(policy_labels.ROLLBACK_DETAIL, .{
        outcome,                       admitted,                               remaining, uncollected, @as(u64, @intFromBool(resident)), disk,
        @as(u64, @intFromBool(files)), @as(u64, @intFromBool(keyboard_bound)),
    });
    return result == .Failed and result.Failed == .Services and admitted == expected and remaining == 0 and
        uncollected == 0 and !resident and disk == 0 and !files and !keyboard_bound;
}

fn childCount(owner: *const Kata) usize {
    const flags = guard.acquire();
    defer guard.release(flags);
    var count: usize = 0;
    var child = kata.state.next(owner);
    while (child) |current| : (child = kata.state.next(current)) count += 1;
    return count;
}

fn monitor(argument: ?*anyopaque) callconv(.{ .x86_64_sysv = .{} }) noreturn {
    const context: *Context = @ptrCast(@alignCast(argument.?));
    context.Outcome = exercise(context);
    thread.finish.complete();
}

fn exercise(context: *const Context) !bool {
    if (!context.Startup) {
        try supervisor.diagnose(context.PulseID);
        return WitnessError.ServiceStartupFailed;
    }
    try keyboard.prove(context.PulseID, context.KeyboardID);
    const exchanged = exchange(context.PulseID) catch |failure| return if (failure == error.DriveLimit) WitnessError.PulseExchangeDeadline else failure;
    if (!exchanged) return false;
    const launched = installed.prove(context.WeaverID) catch |failure| return if (failure == error.DriveLimit) WitnessError.InstalledLaunchDeadline else failure;
    if (!launched) return false;
    try ordinary.prove(context.WeaverID);
    try inventory.prove(context.PulseID);
    try storage.prove(context.PulseID, context.DiskID);
    if (!authority.readyFor(context.PulseID, context.DiskID) or !afs.readyFor(context.PulseID, context.AfsID)) return false;
    try bundle.prove(context.PulseID, context.AfsID, context.InitialInventory, context.DiskID);
    try display.prove(context.PulseID, context.DisplayID);
    const supervised = supervisor.prove(context.PulseID) catch |failure| return if (failure == error.DriveLimit) WitnessError.SupervisorExerciseDeadline else failure;
    return supervised and deviceOwner(.Framebuffer, locators.FIRMWARE_SURFACE) == null and deviceOwner(.Keyboard, ports.IRQ) == null;
}

fn exchange(identifier: u64) !bool {
    var client = try harness.create();
    defer harness.dispose(client.ID);
    try harness.descriptorFor(&client, identifier, status.QUERY, 0, 0);
    try harness.install(&client, &.{
        harness.call(&client),
        harness.call(&client),
        .{ .Service = .BootstrapWeaver, .First = .{ .Immediate = @intFromEnum(Operation.Start) } },
        .{ .Service = .Yield, .ServiceValue = fixture.LEGACY_AHCI_SERVICE },
        .{ .Service = .Device },
        .{ .Service = .Yield, .ServiceValue = fixture.LEGACY_DISPLAY_SERVICE },
    });
    try harness.start(&client);
    try harness.waitStep(&client, 1);
    const ready = try replyIs(&client, 1, identifier, status.READY);
    try harness.descriptorFor(&client, identifier, status.QUERY, 1, 0);
    try harness.advance(&client, 1);
    try harness.waitStep(&client, 2);
    const refused = try replyIs(&client, 2, identifier, status.UNSUPPORTED);
    try harness.advance(&client, 2);
    try harness.waitStep(&client, 3);
    const denied = try harness.resultIs(&client, 3, .InvalidCaller, 0);
    try harness.advance(&client, 3);
    try harness.waitStep(&client, 4);
    const disk_denied = try harness.resultIs(&client, 4, .Unsupported, 0);
    try harness.advance(&client, 4);
    try harness.waitStep(&client, 5);
    const keyboard_denied = try harness.resultIs(&client, 5, .InvalidCaller, 0);
    try harness.advance(&client, 5);
    try harness.waitStep(&client, 6);
    const display_denied = try harness.resultIs(&client, 6, .Unsupported, 0);
    try harness.advance(&client, 6);
    return ready and refused and denied and disk_denied and keyboard_denied and display_denied;
}

fn deviceOwner(kind: Kind, location: u64) ?*Kata {
    return instances.assignedOwner(instances.find(kind, location) orelse return null);
}

fn waiting(pulse: Prepared) bool {
    const mailbox = postman.inbox.find(pulse.Owner) orelse return false;
    return pulse.Owner.State == .Sleeping and pulse.Thread.Mode == .Persona and
        pulse.Thread.Status == .Blocked and !pulse.Thread.User.Faulted and mailbox.Receivers.Count == 1;
}

fn replyIs(actor: *const Actor, step: usize, sender: u64, kind: u64) !bool {
    const reply = try harness.header(actor);
    return try harness.resultIs(actor, step, .Success, 0) and reply.Sender == sender and
        reply.Type == kind and reply.Length == 0 and reply.ReplyTicket == 0;
}
