//! Run A Compiler Bound Main And Observe Its Sibling Thread

const std = @import("std");

const bootstrap = @import("mirai").bootstrap.image;
const drive = @import("tests").guest.support.drive;
const guard = @import("asm").interrupts.guard;
const harness = @import("tests").guest.postman.harness;
const identities = @import("tests").fixtures.strings.entry;
const inputs = @import("tests").fixtures.constants.elf.layout;
const kata = @import("mirai").kata;
const labels = @import("tests").guest.strings.elf;
const limits = @import("tests").guest.constants.guest;
const sensei = @import("mirai").sensei;
const thread = @import("mirai").thread;
const user = @import("mirai").user;
const verify = @import("tests").guest.support.verify;
const witness = @import("tests").fixtures.constants.entry;

const IMAGE = @embedFile("ordinaryimage");

pub fn run() !void {
    const launcher = thread.state.getCurrent().?.Owner;
    const app = try bootstrap.prepare.prepare(launcher, IMAGE, .{
        .StackBase = inputs.STACK_ADDRESS,
        .StackPages = 2,
        .Record = .{ .Identity = identities.ORDINARY, .Parameters = &.{} },
    });
    defer harness.dispose(app.ID);
    try user.memory.allocate.allocate(app.Owner, witness.ADDRESS);
    try user.memory.finalize.finalize(app.Owner, witness.ADDRESS, .ReadWrite);
    {
        const flags = guard.acquire();
        defer guard.release(flags);
        _ = try bootstrap.start.start(app);
        try sensei.control.start(try thread.create.create(app.Owner, companion, null));
    }
    drive.run();
    const result = try kata.completion.lifetime.collect(app.ID);
    verify.require(result == .Completed and kata.state.findByID(app.ID) == null, labels.MAIN_COMPLETED);
}

fn companion(_: ?*anyopaque) callconv(.{ .x86_64_sysv = .{} }) noreturn {
    const owner = thread.state.getCurrent().?.Owner;
    var attempts: usize = 0;
    while (owner.LiveThreadCount > 1 and attempts < limits.DRIVE_LIMIT) : (attempts += 1)
        sensei.run.yield() catch |failure| verify.failure(failure);
    var marker: u64 = 0;
    user.copy.transfer.read(owner, std.mem.asBytes(&marker), witness.ADDRESS) catch |failure| verify.failure(failure);
    verify.require(marker == witness.WRITTEN and owner.State == .Alive and owner.LiveThreadCount == 1 and owner.ThreadCount == 1, labels.MAIN_SIBLING);
    thread.finish.complete();
}
