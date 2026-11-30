//! Operate On This Kata's Assigned Device

const catalog = @import("sdk").device.identity.catalog;
const invoke = @import("sdk").invocation.call.native;

const Interface = @import("sdk").device.types.contract.Interface;
const Offer = @import("sdk").device.types.offer.Offer;
const Operation = @import("sdk").device.types.operation.Operation;
const Result = @import("sdk").invocation.types.protocol.Result;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn assigned() Result {
    return perform(.Lease, 0);
}

pub fn live(handle: u64) bool {
    if (handle == 0) return false;
    const lease = assigned();
    return lease.Status == @intFromEnum(Status.Success) and lease.Value == handle;
}

pub fn offer(interface: Interface) Offer {
    return .{ .Interface = @intFromEnum(interface), .Version = catalog.protocol(interface).Version };
}

pub fn matches(received: Offer, interface: Interface) bool {
    const expected = offer(interface);
    return received.Interface == expected.Interface and received.Version == expected.Version;
}

pub fn probeStream(handle: u64) Result {
    return perform(.StreamProbe, handle);
}

pub fn readStream(handle: u64) Result {
    return perform(.StreamNext, handle);
}

fn perform(operation: Operation, handle: u64) Result {
    return invoke.call(.Device, @intFromEnum(operation), handle, 0, 0);
}
