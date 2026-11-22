//! Controlled Persona Mode Invocation Dispatch

const std = @import("std");

const bootstrap = @import("mirai").invocations.bootstrap;
const completion = @import("mirai").invocations.completion;
const constants = @import("mirai").invocations.constants.abi;
const cpu = @import("asm").cpu;
const inventory = @import("mirai").invocations.device.inventory;
const ipc = @import("mirai").invocations.postman;
const lifecycle = @import("mirai").invocations.lifecycle;
const messages = @import("mirai").thread.strings.shift.messages;
const provision = @import("mirai").invocations.provision;
const resource = @import("mirai").invocations.device.resource;
const selectors = @import("mirai").boot.constants.gdt.selectors;
const sensei = @import("mirai").sensei;
const thread = @import("mirai").thread;
const types = @import("shared").invocation.types.protocol;

const InterruptFrame = @import("mirai").interrupts.types.frame.InterruptFrame;

export fn invocation_dispatch(frame: *InterruptFrame) void {
    if ((frame.CS & cpu.constants.user.entry.SELECTOR_RPL_MASK) != cpu.constants.user.entry.SELECTOR_RPL_USER) {
        frame.RAX = @intFromEnum(types.Status.InvalidCaller);
        frame.RDX = 0;
        return;
    }
    const current = thread.state.getCurrent() orelse @panic(messages.INVALID_CONTEXT);
    if (current.Mode != .Persona or !current.Managed or current.Status != .Running or
        (cpu.state.readFlags() & cpu.constants.control.registers.RFLAGS_INTERRUPT_ENABLE) != 0) @panic(messages.INVALID_CONTEXT);
    if (frame.CS != (@as(u64, selectors.USER_CODE_SELECTOR) | selectors.RING_3) or
        frame.SS != (@as(u64, selectors.USER_DATA_SELECTOR) | selectors.RING_3))
        thread.user.fault(constants.INVALID_RETURN_VECTOR, 0, frame.RIP, frame.RIP, frame.RSP);
    lifecycle.current.dispatch(frame);
    if (!thread.user.validReturn(current, frame.RIP, frame.RSP))
        thread.user.fault(constants.INVALID_RETURN_VECTOR, 0, frame.RIP, frame.RIP, frame.RSP);
    frame.RFLAGS = (frame.RFLAGS & constants.USER_FLAGS_MASK) | constants.USER_FLAGS_REQUIRED;
    const service = std.enums.fromInt(types.Service, frame.RAX) orelse {
        frame.RAX = @intFromEnum(types.Status.Unsupported);
        frame.RDX = 0;
        return;
    };
    switch (service) {
        .Send, .Receive, .Call, .Reply, .CollectReply, .Close, .CallTimed, .ReceiveActivity => ipc.dispatch(current, frame, @intFromEnum(service)),
        .ObserveCompletion, .WaitCompletion, .CollectCompletion, .WaitCompletionTimed => completion.dispatch.dispatch(current, frame, @intFromEnum(service)),
        .StopChild => lifecycle.child.dispatch(current, frame),
        .BootstrapWeaver => bootstrap.weaver.dispatch(current, frame),
        .BootstrapStorage => bootstrap.storage.dispatch(current, frame),
        .Device => resource.dispatch(current, frame),
        .DeviceInventory => inventory.dispatch(current, frame),
        .Provision => provision.dispatch(current, frame),
        .Query => {
            frame.RAX = @intFromEnum(types.Status.Success);
            frame.RDX = 0;
            switch (frame.RDI) {
                @intFromEnum(types.Query.ABI) => frame.RDX = constants.VERSION,
                @intFromEnum(types.Query.Kata) => frame.RDX = current.Owner.ID,
                else => frame.RAX = @intFromEnum(types.Status.InvalidArgument),
            }
        },
        .Yield => {
            frame.RAX = @intFromEnum(types.Status.Success);
            frame.RDX = 0;
            sensei.run.reschedule(false);
        },
        .FinishThread, .Exit => unreachable,
    }
}
