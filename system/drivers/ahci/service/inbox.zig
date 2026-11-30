//! Serve Scoped Read Only Sector Requests From Pulse

const std = @import("std");

const disk = @import("../device/disk.zig");
const driver = @import("sdk").device.constants.messages;
const invoke = @import("sdk").invocation.call.native;
const lease = @import("sdk").device.lease;
const protocol = @import("sdk").storage.constants.postman;
const service = @import("sdk").postman.constants.protocol;

const Header = @import("sdk").postman.types.letter.Header;
const Status = @import("sdk").invocation.types.protocol.Status;
const Volume = @import("sdk").storage.types.volume.Volume;

pub fn listen(volume: Volume, supervisor: u64) noreturn {
    const offer = lease.offer(.Block);
    var request: [service.MAX_PAYLOAD_BYTES]u8 = undefined;
    var output: [protocol.SECTOR_BYTES]u8 = undefined;
    var header: Header = undefined;
    while (true) {
        const arrived = invoke.call(.Receive, @intFromPtr(&request), request.len, @intFromPtr(&header), 0);
        if (arrived.Status != @intFromEnum(Status.Success)) stop(arrived.Status);
        if (header.ReplyTicket == 0) continue;
        const accepted = header.Type == protocol.READ and header.Length == @sizeOf(u64) and arrived.Value == @sizeOf(u64) and
            (header.Sender == supervisor or disk.allowsReader(header.Sender)) and
            read(volume, std.mem.readInt(u64, request[0..@sizeOf(u64)], .little), &output);
        if (!disk.available()) stop(@intFromEnum(Status.InvalidState));
        const supervised = header.Sender == supervisor and header.Length == 0 and arrived.Value == 0;
        const closing = supervised and header.Type == service.SERVICE_STOP;
        const offering = supervised and header.Type == driver.QUERY;
        const kind = if (accepted) protocol.SECTOR else if (closing) service.SERVICE_STOPPED else if (offering) driver.OFFER else protocol.REFUSED;
        const address = if (accepted) @intFromPtr(&output) else if (offering) @intFromPtr(&offer) else 0;
        const length: usize = if (accepted) output.len else if (offering) @sizeOf(@TypeOf(offer)) else 0;
        const reply = invoke.call(.Reply, header.ReplyTicket, address, length, kind);
        switch (reply.Status) {
            @intFromEnum(Status.Success), @intFromEnum(Status.PeerGone), @intFromEnum(Status.InvalidReply) => {},
            else => stop(reply.Status),
        }
        if (closing) stop(0);
    }
}

fn read(volume: Volume, sector: u64, output: []u8) bool {
    if (sector > volume.LastLBA - volume.FirstLBA) return false;
    disk.readSector(volume.FirstLBA + sector, output) catch return false;
    return true;
}

pub fn stop(code: u64) noreturn {
    _ = invoke.call(.Exit, code, 0, 0, 0);
    @trap();
}
