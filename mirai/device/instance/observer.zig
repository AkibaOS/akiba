//! Wake The Inventory Subscriber Without Allocating A Letter

const guard = @import("asm").interrupts.guard;
const mailbox = @import("mirai").postman.inbox;
const messages = @import("mirai").device.strings.instance.messages;
const sensei = @import("mirai").sensei;
const threads = @import("mirai").thread.state;

const Observer = @import("mirai").device.types.instance.observer.Observer;
const Thread = @import("mirai").thread.types.thread.Thread;

var active: ?Observer = null;

pub fn watch(target: *Thread, observed: u64, revision: u64) !u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const generation = threads.generation(target) orelse return error.InvalidCaller;
    if (observed > revision) return error.InvalidArgument;
    if (subscriber()) |current| {
        if (current.Thread != target) return error.InvalidState;
        if (observed < current.Acknowledged) return error.InvalidArgument;
    }
    active = .{ .Thread = target, .Generation = generation, .Acknowledged = observed };
    return revision;
}

pub fn pending(target: *const Thread, revision: u64) bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    const current = active orelse return false;
    return current.Thread == target and current.Acknowledged < revision and subscriber() != null;
}

pub fn changed(revision: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    const current = subscriber() orelse return;
    if (current.Acknowledged >= revision) return;
    const inbox = mailbox.find(current.Thread.Owner) orelse return;
    const record = sensei.registry.find(current.Thread) orelse return;
    if (record.Queue != &inbox.Receivers) return;
    _ = sensei.wait.wake(current.Thread) catch @panic(messages.INVALID_SUBSCRIBER);
}

fn subscriber() ?Observer {
    const current = active orelse return null;
    if (threads.generation(current.Thread) != current.Generation or current.Thread.Status == .Stopped) return null;
    return current;
}
