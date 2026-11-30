//! Hosted Compiler Command Entry

const std = @import("std");

const mkbinary = @import("mkbinary");
const labels = mkbinary.strings.command;

pub fn main() !void {
    const allocator = std.heap.page_allocator;
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if (args.len == 2 and same(args[1], labels.HELP)) {
        usage();
        mkbinary.package.help.manifest();
        return;
    }
    if ((args.len == 7 or args.len == 8) and same(args[1], labels.BUILD)) {
        return mkbinary.package.create.publish(allocator, .{
            .Input = .{ .Source = .{ .Path = args[2], .Sdk = args[5], .Backend = if (args.len == 8) args[7] else null } },
            .Manifest = args[3],
            .Identity = args[4],
            .Destination = args[6],
        });
    }
    if (args.len == 6 and same(args[1], labels.PACK)) {
        return mkbinary.package.create.publish(allocator, .{
            .Input = .{ .Linked = args[2] },
            .Manifest = args[3],
            .Identity = args[4],
            .Destination = args[5],
        });
    }
    if (args.len == 3 and same(args[1], labels.INSPECT)) return mkbinary.package.verify.inspect(allocator, args[2]);
    usage();
    return error.InvalidArguments;
}

fn usage() void {
    std.debug.print(labels.USAGE, .{});
}

fn same(left: []const u8, right: []const u8) bool {
    return std.mem.eql(u8, left, right);
}
