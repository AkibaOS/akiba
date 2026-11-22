//! Checked Launch Record Lengths And Logical Launcher

pub const Layout = struct {
    IdentityLength: u64,
    ParameterLength: u64,
    LauncherID: u64,
    ByteLength: u64,
};
