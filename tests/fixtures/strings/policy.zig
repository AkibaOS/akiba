//! Installed Fixture For Native Inventory Driven Planning

pub const IDENTITY = "policyprobe";
pub const MANIFEST_PATH = "system/drivers/policyprobe.driver/bundle.world";
pub const BINARY_PATH = "system/drivers/policyprobe.driver/binary";
pub const MANIFEST = "bundle abi=1 type=driver { provides \"block\" version=1; matches compatible \"pci.class.010601\"; }\n";
pub const WORLD = "provider block restart=1\nprefer block binary=policyprobe\n";
