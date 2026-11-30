//! Serve AFS Requests From The Initial System Owner

const invoke = @import("sdk").invocation.call.native;
const letters = @import("sdk").afs.constants.service.postman;
const limits = @import("sdk").postman.constants.protocol;
const request = @import("../request/request.zig");

const Catalog = @import("sdk").afs.types.reader.Catalog;
const Header = @import("sdk").postman.types.letter.Header;
const Mount = @import("sdk").afs.types.service.mount.Mount;
const RecentUnit = @import("../../types/service/unit.zig").RecentUnit;
const Reply = @import("../../types/service/reply.zig").Reply;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn listen(catalog: *const Catalog, settings: Mount, supervisor: u64, scratch: []u8) noreturn {
    var incoming: [limits.MAX_PAYLOAD_BYTES]u8 = undefined;
    var output: [limits.MAX_PAYLOAD_BYTES]u8 = undefined;
    var header: Header = undefined;
    var recent: RecentUnit = .{};
    while (true) {
        const arrived = invoke.call(.Receive, @intFromPtr(&incoming), incoming.len, @intFromPtr(&header), 0);
        if (arrived.Status != @intFromEnum(Status.Success)) stop(arrived.Status);
        if (header.ReplyTicket == 0) continue;
        const response: Reply = if ((header.Sender == supervisor or header.Sender == settings.WeaverID) and
            arrived.Value == header.Length and arrived.Value <= incoming.len)
            request.respond(catalog, &recent, header.Type, incoming[0..@intCast(arrived.Value)], &output, scratch)
        else
            .{ .Kind = letters.REFUSED };
        const replied = invoke.call(.Reply, header.ReplyTicket, if (response.Length == 0) 0 else @intFromPtr(&output), response.Length, response.Kind);
        switch (replied.Status) {
            @intFromEnum(Status.Success), @intFromEnum(Status.PeerGone), @intFromEnum(Status.InvalidReply) => {},
            else => stop(replied.Status),
        }
    }
}

pub fn stop(code: u64) noreturn {
    _ = invoke.call(.Exit, code, 0, 0, 0);
    @trap();
}
