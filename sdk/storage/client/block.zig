//! Read One Sector From An Assigned Block Provider

const std = @import("std");

const invoke = @import("sdk").invocation.call.native;
const protocol = @import("sdk").storage.constants.postman;

const BlockError = @import("sdk").storage.errors.block.BlockError;
const Call = @import("sdk").postman.types.call.Call;
const Exchange = @import("sdk").storage.types.block.Exchange;
const Header = @import("sdk").postman.types.letter.Header;
const Result = @import("sdk").invocation.types.protocol.Result;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn read(provider: u64, sector: u64, output: []u8) BlockError!void {
    return readWith(provider, sector, output, 0, direct);
}

pub fn readWith(provider: u64, sector: u64, output: []u8, ticks: u64, exchange: Exchange) BlockError!void {
    if (output.len != protocol.SECTOR_BYTES) return error.InvalidSectorBuffer;
    var request: [@sizeOf(u64)]u8 = undefined;
    std.mem.writeInt(u64, &request, sector, .little);
    var header: Header = undefined;
    const descriptor: Call = .{
        .Destination = provider,
        .Type = protocol.READ,
        .Request = @intFromPtr(&request),
        .RequestLength = request.len,
        .Reply = @intFromPtr(output.ptr),
        .ReplyCapacity = output.len,
        .Metadata = @intFromPtr(&header),
    };
    const result = exchange(&descriptor, ticks);
    if (result.Status != @intFromEnum(Status.Success) or result.Value != output.len or
        header.Sender != provider or header.Type != protocol.SECTOR or
        header.Length != output.len or header.ReplyTicket != 0) return error.ReadFailed;
}

fn direct(descriptor: *const Call, _: u64) Result {
    return invoke.call(.Call, @intFromPtr(descriptor), 0, 0, 0);
}
