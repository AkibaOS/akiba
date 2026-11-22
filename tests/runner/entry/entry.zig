//! Manual Guest Check Host Entry

const std = @import("std");

const execute = @import("tests").runner.session.execute;
const strings = @import("tests").runner.strings.runner;

pub fn main() void {
    launch() catch |failure| {
        if (failure != error.GuestChecksCancelled and failure != error.GuestSuiteFailed) std.debug.print(strings.RESULT_FAIL, .{@errorName(failure)});
        std.process.exit(1);
    };
}

fn launch() !void {
    var arguments = try std.process.argsWithAllocator(std.heap.page_allocator);
    defer arguments.deinit();
    _ = arguments.next();
    var unattended = false;
    var ahci = false;
    var image: ?[]const u8 = null;
    while (arguments.next()) |argument| {
        if (std.mem.eql(u8, argument, strings.UNATTENDED) and !unattended) {
            unattended = true;
        } else if (std.mem.eql(u8, argument, strings.AHCI) and !ahci) {
            ahci = true;
        } else if (std.mem.eql(u8, argument, strings.IMAGE_OPTION) and image == null) {
            const path = arguments.next() orelse return error.InvalidRunnerArguments;
            if (path.len == 0 or std.mem.startsWith(u8, path, strings.OPTION_PREFIX)) return error.InvalidRunnerArguments;
            image = path;
        } else return error.InvalidRunnerArguments;
    }
    return execute.run(unattended, ahci, image);
}
