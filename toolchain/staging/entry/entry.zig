//! Execute One Owned Host Stage Operation

const std = @import("std");

const staging = @import("staging");
const labels = staging.strings.command;

pub fn main() !void {
    const allocator = std.heap.page_allocator;
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if (args.len == 3 and std.mem.eql(u8, args[1], labels.STAGE)) {
        const script = try std.fs.File.stdin().readToEndAlloc(allocator, staging.constants.bounds.RECIPE_BYTES);
        defer allocator.free(script);
        if (script.len == 0 or script[script.len - 1] != 0) return error.InvalidArguments;
        var parts = std.mem.splitScalar(u8, script[0 .. script.len - 1], 0);
        var entries: std.ArrayList([]const u8) = .empty;
        defer entries.deinit(allocator);
        while (parts.next()) |entry| try entries.append(allocator, entry);
        return staging.tree.copy.stage(allocator, args[2], entries.items);
    }
    if (args.len == 3 and std.mem.eql(u8, args[1], labels.DESCRIBE)) {
        std.debug.print(labels.PREPARED, .{args[2]});
        return;
    }
    if (args.len == 5 and std.mem.eql(u8, args[1], labels.PUBLISH)) return staging.publication.publish.disk(allocator, args[2], args[3], args[4]);
    if (args.len >= 8 and std.mem.eql(u8, args[1], staging.strings.launch.options.LAUNCH)) return staging.launch.qemu.run(allocator, .{
        .Image = args[2],
        .Qemu = args[3],
        .Code = args[4],
        .Vars = args[5],
        .Port = try std.fmt.parseInt(u16, args[6], 10),
        .Serial = args[7],
        .Extra = args[8..],
    });
    return error.InvalidArguments;
}
