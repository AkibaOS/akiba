//! Hikari Partition Discovery Errors

const ProbeError = @import("hikari").disk.errors.probe.ProbeError;

pub const DiscoveryError = ProbeError || error{ AmbiguousDisk, InvalidFirmwareReply };
