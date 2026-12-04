//! Select The Strongest Driver Match Without Overriding An Explicit Preference

const std = @import("std");

const lease = @import("sdk").device.lease;
const manifest = @import("shared").bundle.manifest.read;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Identity = @import("sdk").device.types.contract.Identity;
const Priority = @import("shared").bundle.types.manifest.descriptor.Priority;

pub fn driver(candidates: []const Candidate, identity: Identity, preferred: ?[]const u8) error{ NoCompatible, Ambiguous, PreferenceInvalid }![]const u8 {
    var selected: ?[]const u8 = null;
    var best: Priority = .Compatible;
    var tied = false;
    for (candidates) |candidate| {
        if (preferred) |name| if (!std.mem.eql(u8, candidate.Identity, name)) continue;
        if (candidate.State != .Description) continue;
        const description = candidate.State.Description;
        const declaration = description.Provider orelse continue;
        if (!lease.matches(declaration, identity.Interface)) continue;
        const priority = manifest.rank(description, identity) orelse continue;
        if (selected == null or @intFromEnum(priority) > @intFromEnum(best)) {
            selected = candidate.Identity;
            best = priority;
            tied = false;
        } else if (priority == best) {
            tied = true;
        }
    }
    if (tied) return error.Ambiguous;
    return selected orelse if (preferred != null) error.PreferenceInvalid else error.NoCompatible;
}

pub fn service(candidates: []const Candidate, identity: []const u8) bool {
    var found = false;
    for (candidates) |candidate| {
        if (!std.mem.eql(u8, candidate.Identity, identity)) continue;
        if (found or candidate.State != .Description or candidate.State.Description.Type != .Service) return false;
        found = true;
    }
    return found;
}
