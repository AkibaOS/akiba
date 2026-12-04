//! Select The Strongest Driver Match Without Overriding An Explicit Preference

const std = @import("std");

const lease = @import("sdk").device.lease;
const manifest = @import("shared").bundle.manifest.read;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Choice = @import("pulse").devices.types.match.Choice;
const View = @import("sdk").device.types.contract.View;

pub fn driver(candidates: []const Candidate, identity: View, preferred: ?[]const u8) error{ NoCompatible, Ambiguous, PreferenceInvalid, ProtocolMismatch }!Choice {
    var best: ?Choice = null;
    var tied = false;
    var rejected_offer = false;
    for (candidates) |*candidate| {
        if (preferred) |name| if (!std.mem.eql(u8, candidate.Identity, name)) continue;
        if (candidate.State != .Description) continue;
        const description = &candidate.State.Description;
        const priority = manifest.rank(description, identity) orelse continue;
        if (description.Provider == null or !lease.matches(description.Provider.?, identity.Interface)) {
            rejected_offer = true;
            continue;
        }
        if (best == null or priority.stronger(best.?.Rank)) {
            best = .{ .Identity = candidate.Identity, .Rank = priority };
            tied = false;
        } else if (priority.same(best.?.Rank)) {
            tied = true;
        }
    }
    if (tied) return error.Ambiguous;
    if (best) |chosen| return chosen;
    if (preferred != null) return error.PreferenceInvalid;
    return if (rejected_offer) error.ProtocolMismatch else error.NoCompatible;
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
