//! Start And Verify The First Resident Weaver

const std = @import("std");

const invoke = @import("shared").invocation.call.native;
const letters = @import("shared").launch.constants.service.postman;
const limits = @import("pulse").world.constants.defaults;
const service = @import("pulse").supervision.client.service;
const status = @import("shared").pulse.constants.boot.weaver;

const Call = @import("sdk").postman.types.call.Call;
const Header = @import("sdk").postman.types.letter.Header;
const Operation = @import("shared").pulse.types.boot.control.Operation;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn start() !u64 {
    const launched = invoke.call(.BootstrapWeaver, @intFromEnum(Operation.Start), 0, 0, 0);
    if (launched.Status != @intFromEnum(Status.Success) or launched.Value == 0) return error.WeaverStartRefused;
    var header: Header = undefined;
    const query: Call = .{
        .Destination = launched.Value,
        .Type = status.QUERY,
        .Request = 0,
        .RequestLength = 0,
        .Reply = 0,
        .ReplyCapacity = 0,
        .Metadata = @intFromPtr(&header),
    };
    const replied = service.timedCall(&query, limits.TIMEOUT_TICKS);
    if (replied.Status != @intFromEnum(Status.Success) or replied.Value != 0 or header.Sender != launched.Value or
        header.Type != status.READY or header.Length != 0 or header.ReplyTicket != 0) return service.rollback(error.WeaverHandshakeRefused, &.{launched.Value});
    const confirmation = invoke.call(.BootstrapWeaver, @intFromEnum(Operation.Confirm), launched.Value, 0, 0);
    if (confirmation.Status != @intFromEnum(Status.Success)) return service.rollback(error.WeaverHandshakeRefused, &.{launched.Value});
    return launched.Value;
}

pub fn configure(weaver: u64, afs: u64) !void {
    var payload: [@sizeOf(u64)]u8 = undefined;
    std.mem.writeInt(u64, &payload, afs, .little);
    var header: Header = undefined;
    const query: Call = .{
        .Destination = weaver,
        .Type = letters.CONFIGURE,
        .Request = @intFromPtr(&payload),
        .RequestLength = payload.len,
        .Reply = 0,
        .ReplyCapacity = 0,
        .Metadata = @intFromPtr(&header),
    };
    const response = service.timedCall(&query, limits.TIMEOUT_TICKS);
    if (response.Status != @intFromEnum(Status.Success) or response.Value != 0 or header.Sender != weaver or
        header.Type != letters.CONFIGURED or header.Length != 0 or header.ReplyTicket != 0) return error.WeaverConfigurationRefused;
}
