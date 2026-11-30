//! Verify The First Four Executables Received Sealed Launch Data

const std = @import("std");

const identity = @import("tests").fixtures.strings.entry;
const kagami = @import("mirai").kagami;
const labels = @import("tests").guest.strings.ahci.record;
const sizes = @import("tests").fixtures.constants.entry;
const thread = @import("mirai").thread;
const user = @import("mirai").user;
const verify = @import("tests").guest.support.verify;

const Kata = @import("mirai").kata.types.kata.Kata;

pub fn prove(pulse: *const Kata, weaver: *const Kata, ahci: *const Kata, afs: *const Kata) !void {
    verify.require(try exact(pulse, 0, identity.PULSE, 0) and try exact(weaver, pulse.ID, identity.WEAVER, 0) and
        try exact(ahci, pulse.ID, identity.AHCI, 0) and try exact(afs, pulse.ID, identity.AFS, sizes.AFS_PARAMETERS), labels.SEALED);
}

pub fn exact(owner: *const Kata, launcher: u64, comptime name: []const u8, parameters: u64) !bool {
    const target = thread.state.firstFor(owner) orelse return false;
    const address = target.User.Argument;
    const root = owner.AddressSpace orelse return false;
    const mapping = kagami.extract.lookup(root, address) orelse return false;
    if (!mapping.UserAccessible or mapping.Writable or mapping.Executable) return false;
    var bytes: [sizes.RECORD_HEADER + name.len]u8 = undefined;
    try user.copy.transfer.read(owner, &bytes, address);
    return std.mem.readInt(u64, bytes[0..8], .little) == 1 and
        std.mem.readInt(u64, bytes[8..16], .little) == name.len and
        std.mem.readInt(u64, bytes[16..24], .little) == parameters and
        std.mem.readInt(u64, bytes[24..32], .little) == launcher and
        std.mem.eql(u8, bytes[sizes.RECORD_HEADER..], name);
}
