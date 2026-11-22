//! Native Supervisor Service World And Identities

pub const IDENTITY = "serviceprobe";
pub const INSTALLED_SERVICE = "system/binaries/" ++ IDENTITY;
pub const WORLD_UNIT = "pulse.world";
pub const WORLD_PATH = "system/world/" ++ WORLD_UNIT;
pub const WORLD =
    \\service "provider" binary="serviceprobe" restart=1 { parameters "provider"; }
    \\service "consumer" binary="serviceprobe" { after "provider"; parameters "consumer"; }
    \\service "early" binary="serviceprobe" restart=1 required=false { parameters "fail"; }
    \\service "missing" binary="missingprobe" required=false
    \\service "silent" binary="serviceprobe" required=false timeout=20 { parameters "silent"; }
    \\service "control" binary="serviceprobe" control=true { parameters "controller"; }
    \\service "keyboard" device="keyboard" location=1 restart=1
    \\service "display" device="framebuffer" location=0 restart=1
    \\service "secondary" device="ahci" location=0x3800 restart=1
;
pub const FAILURE = "fail";
pub const SILENT = "silent";
pub const CONTROLLER = "controller";
