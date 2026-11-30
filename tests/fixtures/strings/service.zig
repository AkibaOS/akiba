//! Native Supervisor Service World And Identities

pub const IDENTITY = "serviceprobe";
pub const INSTALLED_BINARY = "system/services/" ++ IDENTITY ++ ".service/binary";
pub const INSTALLED_MANIFEST = "system/services/" ++ IDENTITY ++ ".service/bundle.world";
pub const MANIFEST = "bundle version=1 abi=1 type=service\n";
pub const WORLD_UNIT = "pulse.world";
pub const WORLD_PATH = "system/world/" ++ WORLD_UNIT;
pub const WORLD =
    \\service "provider" binary="serviceprobe" restart=1 { parameters "provider"; }
    \\service "consumer" binary="serviceprobe" { after "provider"; parameters "consumer"; }
    \\service "early" binary="serviceprobe" restart=1 required=false { parameters "fail"; }
    \\service "missing" binary="missingprobe" required=false
    \\service "silent" binary="serviceprobe" required=false timeout=20 { parameters "silent"; }
    \\service "control" binary="serviceprobe" control=true { parameters "controller"; }
    \\provider keyboard restart=1
    \\provider display restart=1
    \\provider block restart=1
    \\prefer block binary=ahci
;
pub const FAILURE = "fail";
pub const SILENT = "silent";
pub const CONTROLLER = "controller";
