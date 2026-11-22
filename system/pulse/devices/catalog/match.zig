//! Select One Compatible Installed Driver Without Falling Back From A Preference

const std = @import("std");

const manifest = @import("shared").bundle.manifest.read;
const policy = @import("pulse").world.constants.defaults;

const Candidate = @import("shared").bundle.types.installed.catalog.Candidate;
const Interface = @import("shared").bundle.types.manifest.descriptor.Interface;
const Kind = @import("shared").device.types.instance.Kind;

pub fn driver(candidates: []const Candidate, interface: Interface, hardware: Kind, preferred: ?[]const u8) error{ NoCompatible, Ambiguous, PreferenceInvalid }![]const u8 {
    var selected: ?[]const u8 = null;
    for (candidates) |candidate| {
        if (preferred) |identity| if (!std.mem.eql(u8, identity, candidate.Identity)) continue;
        if (candidate.State != .Description or !manifest.supports(candidate.State.Description, interface, hardware, policy.PROVIDER_VERSION)) continue;
        if (selected != null) return error.Ambiguous;
        selected = candidate.Identity;
    }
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
