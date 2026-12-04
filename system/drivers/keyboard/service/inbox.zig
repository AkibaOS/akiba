//! Serve Normalized Input To The Supervising Kata

const std = @import("std");

const decode = @import("../input/decode.zig");
const driver = @import("sdk").device.constants.messages;
const invoke = @import("sdk").invocation.call.native;
const lease = @import("sdk").device.lease;
const protocol = @import("sdk").keyboard.constants.postman;
const queue = @import("queue.zig");
const service = @import("sdk").postman.constants.protocol;

const Event = @import("sdk").keyboard.types.event.Event;
const Header = @import("sdk").postman.types.letter.Header;
const Offer = @import("sdk").device.types.offer.Offer;
const Queue = @import("../types/service/queue.zig").Queue;
const State = @import("../input/types/state.zig").State;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn listen(supervisor: u64, declared: Offer) noreturn {
    const assignment = lease.assigned();
    if (assignment.Status != @intFromEnum(Status.Success)) stop(assignment.Status);
    var pending: Queue = .{};
    var decoder: State = .{};
    var active = false;
    var payload: [service.MAX_PAYLOAD_BYTES]u8 = undefined;
    var header: Header = undefined;
    while (true) {
        if (active) {
            const next = lease.readStream(assignment.Value);
            switch (next.Status) {
                @intFromEnum(Status.Success) => {
                    if (next.Value > std.math.maxInt(u8)) stop(@intFromEnum(Status.InvalidState));
                    if (decode.feed(&decoder, @intCast(next.Value))) |event| queue.push(&pending, event);
                    continue;
                },
                @intFromEnum(Status.InputLost) => {
                    decoder = .{};
                    queue.lost(&pending);
                    continue;
                },
                @intFromEnum(Status.WouldBlock) => {},
                else => stop(next.Status),
            }
        }
        const arrived = invoke.call(.Receive, @intFromPtr(&payload), payload.len, @intFromPtr(&header), 0);
        if (arrived.Status != @intFromEnum(Status.Success)) stop(arrived.Status);
        if (!lease.live(assignment.Value)) stop(@intFromEnum(Status.InvalidState));
        if (header.ReplyTicket == 0) continue;
        var kind = service.REFUSED;
        var event: ?Event = null;
        var offer: ?Offer = null;
        var closing = false;
        if (header.Sender == supervisor and header.Length == 0 and arrived.Value == 0) {
            switch (header.Type) {
                driver.QUERY => {
                    const result = lease.probeStream(assignment.Value);
                    if (result.Status == @intFromEnum(Status.Success)) {
                        active = true;
                        offer = declared;
                        kind = driver.OFFER;
                    }
                },
                service.SERVICE_STOP => {
                    kind = service.SERVICE_STOPPED;
                    closing = true;
                },
                protocol.READ => if (active) {
                    if (pending.Lost) {
                        pending.Lost = false;
                        kind = protocol.LOST;
                    } else {
                        event = queue.take(&pending);
                        kind = if (event != null) protocol.EVENT else protocol.EMPTY;
                    }
                },
                else => {},
            }
        }
        const reply = if (offer) |*value|
            invoke.call(.Reply, header.ReplyTicket, @intFromPtr(value), @sizeOf(Offer), kind)
        else if (event) |*value|
            invoke.call(.Reply, header.ReplyTicket, @intFromPtr(value), @sizeOf(Event), kind)
        else
            invoke.call(.Reply, header.ReplyTicket, 0, 0, kind);
        switch (reply.Status) {
            @intFromEnum(Status.Success), @intFromEnum(Status.PeerGone), @intFromEnum(Status.InvalidReply) => {},
            else => stop(reply.Status),
        }
        if (closing) stop(0);
    }
}

pub fn stop(code: u64) noreturn {
    _ = invoke.call(.Exit, code, 0, 0, 0);
    @trap();
}
