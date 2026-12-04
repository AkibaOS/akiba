//! Independent Typed World And Bundle Policy Inputs

pub const RULES =
    \\service reader binary=files {
    \\    after block
    \\    parameters "raw input"
    \\}
    \\provider block restart=1
;
pub const OPTIONAL = "provider block required=false\n";
pub const REQUIRED = "provider block\n";
pub const RESTARTING = "provider block restart=1\n";
pub const ONLY_SERVICE = "service reader binary=files\n";
pub const PREFERRED = "prefer block binary=alternate\nprovider block\n";
pub const MISSING_PREFERENCE = "prefer block binary=alternate\n";
pub const REPEATED_PREFERENCE = "provider block\nprefer block binary=alternate\nprefer block binary=primary\n";
pub const DUPLICATE_RULE = "provider block\nservice block binary=files\n";
pub const MISSING_DEPENDENCY = "service reader binary=files { after block; }\n";
pub const CYCLE = "service left binary=files { after right; }\nservice right binary=files { after left; }\n";
pub const STABLE_ORDER = "provider block\nservice reader binary=files { after block; }\nservice neither binary=files\n";
pub const BACKWARD_ORDER = "service reader binary=files { after block; }\nprovider block\nservice neither binary=files\n";
pub const NUMERIC = "service disk device=ahci location=0x3800\n";
pub const DRIVER = "bundle abi=1 type=driver { matches source=pci class=\"010601\"; }\n";
pub const SERVICE = "bundle abi=1 type=service\n";
pub const FIRST_EXACT = "firstexact";
pub const SECOND_EXACT = "secondexact";
pub const BOARD = "board";
pub const REVISION = "revision";
pub const BOARD_REVISION = "boardrevision";
pub const BOARD_DRIVER = "bundle abi=1 type=driver { matches source=pci vendor=\"8086\" device=\"2922\" subvendor=\"1234\" subdevice=\"1100\"; }\n";
pub const REVISION_DRIVER = "bundle abi=1 type=driver { matches source=pci vendor=\"8086\" device=\"2922\" revision=\"a8\"; }\n";
pub const BOARD_REVISION_DRIVER = "bundle abi=1 type=driver { matches source=pci vendor=\"8086\" device=\"2922\" subvendor=\"1234\" subdevice=\"1100\" revision=\"a7\"; }\n";
pub const PRIMARY = "primary";
pub const ALTERNATE = "alternate";
pub const FILES = "files";
pub const BLOCK = "block";
pub const READER = "reader";
