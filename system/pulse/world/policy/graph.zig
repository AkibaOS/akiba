//! Validate And Order The Full Supervisor Dependency Graph

const std = @import("std");

const WorldError = @import("pulse").world.errors.parse.document.WorldError;

pub fn order(allocator: std.mem.Allocator, rules: anytype) WorldError![]usize {
    const length = rules.len;
    var identities: std.StringHashMapUnmanaged(usize) = .empty;
    defer identities.deinit(allocator);
    for (rules, 0..) |rule, index| {
        const entry = try identities.getOrPut(allocator, rule.Name);
        if (entry.found_existing) return error.DuplicateService;
        entry.value_ptr.* = index;
    }
    const pending = try allocator.alloc(usize, length);
    defer allocator.free(pending);
    const offsets = try allocator.alloc(usize, length + 1);
    defer allocator.free(offsets);
    @memset(offsets, 0);
    for (rules, 0..) |rule, index| {
        pending[index] = rule.After.len;
        for (rule.After) |name| offsets[(identities.get(name) orelse return error.MissingDependency) + 1] += 1;
    }
    for (offsets[1..], offsets[0..length]) |*end, start| end.* += start;
    const cursors = try allocator.dupe(usize, offsets[0..length]);
    defer allocator.free(cursors);
    const dependents = try allocator.alloc(usize, offsets[length]);
    defer allocator.free(dependents);
    for (rules, 0..) |rule, index| for (rule.After) |name| {
        const dependency = identities.get(name).?;
        dependents[cursors[dependency]] = index;
        cursors[dependency] += 1;
    };
    const waves = try allocator.alloc(usize, length);
    defer allocator.free(waves);
    @memset(waves, 0);
    const result = try allocator.alloc(usize, length);
    errdefer allocator.free(result);
    var tail: usize = 0;
    for (pending, 0..) |count, index| if (count == 0) {
        result[tail] = index;
        tail += 1;
    };
    var head: usize = 0;
    while (head < tail) : (head += 1) {
        const index = result[head];
        for (dependents[offsets[index]..offsets[index + 1]]) |requester| {
            waves[requester] = @max(waves[requester], waves[index] + @intFromBool(requester < index));
            pending[requester] -= 1;
            if (pending[requester] == 0) {
                result[tail] = requester;
                tail += 1;
            }
        }
    }
    if (tail != length) return error.DependencyCycle;
    std.mem.sort(usize, result, @as([]const usize, waves), earlier);
    return result;
}

fn earlier(waves: []const usize, left: usize, right: usize) bool {
    return if (waves[left] == waves[right]) left < right else waves[left] < waves[right];
}
