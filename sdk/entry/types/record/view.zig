//! Borrowed Launch Data In An Executable's Sealed Mapping

pub const View = struct {
    Identity: []const u8,
    Parameters: []const u8,
    LauncherID: u64,
};
