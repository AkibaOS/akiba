//! Wake Inventory Subscribers Without Allocating Letters

const guard = @import("asm").interrupts.guard;
const limits = @import("mirai").device.constants.instance.limits;
const mailbox = @import("mirai").postman.inbox;
const messages = @import("mirai").device.strings.instance.messages;
const sensei = @import("mirai").sensei;
const threads = @import("mirai").thread.state;

const Observer = @import("mirai").device.types.instance.observer.Observer;
const Thread = @import("mirai").thread.types.thread.Thread;

var observers: [limits.MAX_OBSERVERS]?Observer = @splat(null);

pub fn watch(target: *Thread, observed: u64, revision: u64) !u64 {
    const flags = guard.acquire();
    defer guard.release(flags);
    const generation = threads.generation(target) orelse return error.InvalidCaller;
    if (observed > revision) return error.InvalidArgument;
    var vacant: ?*?Observer = null;
    for (&observers) |*slot| {
        if (slot.*) |current| {
            if (live(current)) {
                if (current.Thread != target) continue;
                if (observed < current.Acknowledged) return error.InvalidArgument;
                slot.* = .{ .Thread = target, .Generation = generation, .Acknowledged = observed };
                return revision;
            }
            slot.* = null;
        }
        if (vacant == null) vacant = slot;
    }
    const slot = vacant orelse return error.CapacityReached;
    slot.* = .{ .Thread = target, .Generation = generation, .Acknowledged = observed };
    return revision;
}

pub fn unwatch(target: *const Thread) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    for (&observers) |*slot| {
        if (slot.*) |current| if (current.Thread == target) {
            slot.* = null;
            return;
        };
    }
}

pub fn pending(target: *const Thread, revision: u64) bool {
    const flags = guard.acquire();
    defer guard.release(flags);
    for (&observers) |*slot| {
        const current = slot.* orelse continue;
        if (current.Thread == target and live(current)) return current.Acknowledged < revision;
    }
    return false;
}

pub fn changed(revision: u64) void {
    const flags = guard.acquire();
    defer guard.release(flags);
    for (&observers) |*slot| {
        const current = slot.* orelse continue;
        if (!live(current)) {
            slot.* = null;
            continue;
        }
        if (current.Acknowledged >= revision) continue;
        const inbox = mailbox.find(current.Thread.Owner) orelse continue;
        const record = sensei.registry.find(current.Thread) orelse continue;
        if (record.Queue != &inbox.Receivers) continue;
        _ = sensei.wait.wake(current.Thread) catch @panic(messages.INVALID_SUBSCRIBER);
    }
}

fn live(current: Observer) bool {
    return threads.generation(current.Thread) == current.Generation and current.Thread.Status != .Stopped;
}
