//! Wait For Service Outcomes And Authenticated Supervisor Requests

const std = @import("std");

const drive = @import("pulse").supervision.runtime.drive;
const invoke = @import("shared").invocation.call.native;
const legacy = @import("shared").pulse.constants.status;
const limits = @import("sdk").postman.constants.protocol;
const policy = @import("pulse").supervision.plan.model;
const protocol = @import("shared").pulse.constants.supervision.protocol;
const pulse = @import("pulse").supervision.inbox;
const reconcile = @import("pulse").supervision.runtime.reconcile;

const Context = @import("pulse").supervision.types.runtime.context.Context;
const Header = @import("sdk").postman.types.letter.Header;
const Snapshot = @import("shared").pulse.types.supervision.report.Snapshot;
const Status = @import("shared").invocation.types.protocol.Status;

pub fn listen(context: *Context) noreturn {
    var payload: [limits.MAX_PAYLOAD_BYTES]u8 = undefined;
    var header: Header = undefined;
    while (true) {
        const arrived = invoke.call(.ReceiveActivity, @intFromPtr(&payload), payload.len, @intFromPtr(&header), 0);
        if (arrived.Status == @intFromEnum(Status.ChildReady)) {
            drive.outcome(context, arrived.Value) catch {
                context.Phase = .Degraded;
                policy.shutdown(context.Plan);
            };
            progress(context);
            continue;
        }
        if (arrived.Status == @intFromEnum(Status.DeviceChanged)) {
            progress(context);
            continue;
        }
        if (arrived.Status != @intFromEnum(Status.Success)) pulse.stop(arrived.Status);
        const bytes = payload[0..@intCast(@min(payload.len, arrived.Value))];
        var report: Snapshot = undefined;
        var length: usize = 0;
        const kind = answer: {
            if (header.Length != bytes.len) break :answer protocol.REFUSED;
            if (header.Type == legacy.QUERY and bytes.len == 0) break :answer legacy.READY;
            if (header.Type == protocol.REPORT and (bytes.len == 0 or bytes.len == @sizeOf(u64))) {
                const index = if (bytes.len == 0) std.math.maxInt(u64) else std.mem.readInt(u64, bytes[0..@sizeOf(u64)], .little);
                report = snapshot(context, index);
                length = @sizeOf(Snapshot);
                break :answer protocol.SNAPSHOT;
            }
            if (header.Type == protocol.SHUTDOWN and bytes.len == 0 and controller(context, header.Sender)) {
                context.Phase = .Stopping;
                policy.shutdown(context.Plan);
                break :answer protocol.SERVICE_STOPPED;
            }
            break :answer legacy.UNSUPPORTED;
        };
        if (header.ReplyTicket != 0) {
            const replied = invoke.call(.Reply, header.ReplyTicket, if (length == 0) 0 else @intFromPtr(&report), length, kind);
            switch (replied.Status) {
                @intFromEnum(Status.Success), @intFromEnum(Status.PeerGone), @intFromEnum(Status.InvalidReply) => {},
                else => pulse.stop(replied.Status),
            }
        }
        progress(context);
    }
}

fn progress(context: *Context) void {
    reconcile.refresh(context) catch |failure| {
        if (failure == error.InventoryChanged) {
            _ = invoke.call(.Yield, 0, 0, 0, 0);
            return;
        }
        reconcile.fail(context);
    };
    drive.run(context) catch {
        if (context.Phase != .Stopping) reconcile.fail(context);
        return;
    };
    if (!context.Plan.Stopping) context.Phase = if (drive.degraded(context)) .Degraded else .Running;
}

fn controller(context: *const Context, identifier: u64) bool {
    for (context.Plan.Jobs, context.Plan.Services) |job, running| {
        if (job.Controller and running.ID == identifier and running.Stage == .Ready) return true;
    }
    return false;
}

fn snapshot(context: *const Context, ordinal: u64) Snapshot {
    var report: Snapshot = .{
        .Phase = context.Phase,
        .Count = context.Plan.Jobs.len,
        .WeaverID = context.WeaverID,
        .AfsID = context.AfsID,
        .DiskID = context.Disk.KataID,
    };
    if (ordinal < context.Plan.Services.len) {
        const job = context.Plan.Jobs[@intCast(ordinal)];
        const running = context.Plan.Services[@intCast(ordinal)];
        report.InstanceID = job.InstanceID orelse 0;
        report.Refusal = if (running.Removed) .DeviceRemoved else if (job.Admission == .Refused) job.Admission.Refused else .None;
        report.Selection = job.Selection;
        if (job.Rank) |rank| {
            report.MatchTier = switch (rank.Tier) {
                .Compatible => .Compatible,
                .Hardware => .Hardware,
            };
            report.MatchOrder = rank.Position + 1;
        }
        if (job.Binary.len <= report.Binary.len) {
            report.BinaryLength = job.Binary.len;
            @memcpy(report.Binary[0..job.Binary.len], job.Binary);
        }
        report.ID = running.ID;
        report.Stage = @intFromEnum(running.Stage);
        report.Starts = running.Starts;
        report.Failures = running.Failures;
        report.StartedAt = running.StartedAt;
        report.StoppedAt = running.StoppedAt;
    }
    return report;
}
