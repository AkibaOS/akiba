//! Serve Mode Queries And Complete Present Requests From Pulse

const blit = @import("../raster/blit.zig");
const driver = @import("sdk").device.constants.messages;
const invoke = @import("sdk").invocation.call.native;
const lease = @import("sdk").device.lease;
const protocol = @import("sdk").display.constants.postman;
const service = @import("sdk").postman.constants.protocol;

const Header = @import("sdk").postman.types.letter.Header;
const Mode = @import("sdk").display.types.mode.Mode;
const Offer = @import("sdk").device.types.offer.Offer;
const Operation = @import("sdk").device.types.operation.Operation;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn listen(supervisor: u64, offer: Offer) noreturn {
    const assignment = lease.assigned();
    if (assignment.Status != @intFromEnum(Status.Success)) stop(assignment.Status);
    var mode: ?Mode = null;
    var payload: [service.MAX_PAYLOAD_BYTES]u8 = undefined;
    var header: Header = undefined;
    while (true) {
        const received = invoke.call(.Receive, @intFromPtr(&payload), payload.len, @intFromPtr(&header), 0);
        if (received.Status != @intFromEnum(Status.Success)) stop(received.Status);
        if (!lease.live(assignment.Value)) stop(@intFromEnum(Status.InvalidState));
        if (header.ReplyTicket == 0) continue;
        var kind = service.REFUSED;
        var output_address: u64 = 0;
        var output_length: u64 = 0;
        var closing = false;
        if (header.Sender == supervisor and header.Length == received.Value and received.Value <= payload.len) {
            const bytes = payload[0..@intCast(received.Value)];
            switch (header.Type) {
                driver.QUERY => if (bytes.len == 0) {
                    mode = describe(assignment.Value);
                    if (mode != null) {
                        kind = driver.OFFER;
                        output_address = @intFromPtr(&offer);
                        output_length = @sizeOf(@TypeOf(offer));
                    }
                },
                service.SERVICE_STOP => if (bytes.len == 0) {
                    kind = service.SERVICE_STOPPED;
                    closing = true;
                },
                protocol.QUERY => if (bytes.len == 0) {
                    if (mode) |*current| {
                        kind = protocol.MODE;
                        output_address = @intFromPtr(current);
                        output_length = @sizeOf(Mode);
                    }
                },
                protocol.PRESENT => if (mode) |current| {
                    if (blit.present(assignment.Value, current, bytes)) kind = protocol.PRESENTED;
                },
                else => {},
            }
        }
        const reply = invoke.call(.Reply, header.ReplyTicket, output_address, output_length, kind);
        switch (reply.Status) {
            @intFromEnum(Status.Success), @intFromEnum(Status.PeerGone), @intFromEnum(Status.InvalidReply) => {},
            else => stop(reply.Status),
        }
        if (closing) stop(0);
    }
}

fn describe(handle: u64) ?Mode {
    var mode: Mode = undefined;
    const result = invoke.call(.Device, @intFromEnum(Operation.SurfaceDescribe), handle, @intFromPtr(&mode), 0);
    return if (result.Status == @intFromEnum(Status.Success) and mode.isValid()) mode else null;
}

pub fn stop(code: u64) noreturn {
    _ = invoke.call(.Exit, code, 0, 0, 0);
    @trap();
}
