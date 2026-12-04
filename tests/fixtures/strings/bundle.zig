//! Independent Installed Bundle Shape And Manifest Fixtures

pub const DESCRIPTOR = "bundle abi=1 type=cli\n";
pub const DRIVER =
    \\bundle abi=1 type=cli type=driver {
    \\    matches source=i8042 port=1 kind=keyboard
    \\}
;
pub const GUI = "bundle abi=1 type=gui\n";
pub const MISSING_TYPE = "bundle abi=1\n";
pub const UNKNOWN_TYPE = "bundle abi=1 type=kernel\n";
pub const LEGACY_SCHEMA_FIELD = "bundle version=1 abi=1 type=cli\n";
pub const UNSUPPORTED_ABI = "bundle abi=2 type=cli\n";
pub const ESCAPE = "bundle abi=1 type=cli { executable \"../binary\"; }";
pub const DUPLICATE_MATCH = "bundle abi=1 type=driver { matches source=i8042 port=1 kind=keyboard; matches kind=keyboard port=1 source=i8042; }";
pub const SERVICE_CLAIMS_DRIVER = "bundle abi=1 type=service { matches source=i8042 port=1 kind=keyboard; }";
pub const DRIVER_WITHOUT_CLAIMS = "bundle abi=1 type=driver\n";
pub const UNKNOWN_ID = "bundle abi=1 type=driver { matches source=example family=teletype; }";
pub const LEGACY_PROVIDES = "bundle abi=1 type=driver { provides \"keyboard\" version=1; matches source=i8042 port=1 kind=keyboard; }";
pub const INVALID_PORT = "bundle abi=1 type=driver { matches source=i8042 port=-1; }";
pub const INVALID_SURFACE = "bundle abi=1 type=driver { matches source=uefi linear=null; }";
pub const EXACT_PCI_DRIVER = "bundle abi=1 type=driver { matches source=pci vendor=\"8086\" device=\"2922\"; }";
pub const INVALID_ID = "bundle abi=1 type=driver { matches source=pci; }";
pub const INVALID_HARDWARE_ID = "bundle abi=1 type=driver { matches vendor=\"8086\" device=\"2922\"; }";
pub const LEGACY_MATCH = "bundle abi=1 type=driver { matches compatible \"pci.class.010601\"; }";
pub const SECOND_PCI_DRIVER = "bundle abi=1 type=driver { matches source=pci vendor=\"1b36\" device=\"000d\"; }";
pub const AHCI_CLASS: u24 = 0x010601;
pub const REORDERED = "bundle abi=1 type=driver { matches kind=keyboard port=2 port=1 source=i8042; }";
pub const WRONG_FIELD_TYPE = "bundle abi=1 type=driver { matches kind=keyboard port=\"1\" source=i8042; }";
pub const USB_PRODUCER = "bundle abi=1 type=driver { matches product=\"5678\" vendor=\"1234\" source=usb; }";
pub const USB_INCOMPLETE = "bundle abi=1 type=driver { matches source=usb product=\"5678\"; }";
pub const STRUCTURED = "bundle abi=1 type=driver { matches source=pci class=\"010601\"; matches source=usb vendor=\"1234\" product=\"5678\"; }";
pub const OTHER_ARCH = "not an executable image";

pub const BINARY_MEMBER = "binary";
pub const MANIFEST_MEMBER = "bundle.world";
pub const CHECK_NAME = "schema-check";
pub const CHECK_MANIFEST = "system/binaries/schema-check.akiba/bundle.world";
pub const CHECK_BINARY = "system/binaries/schema-check.akiba/binary";
pub const CHECK_MISSING = "system/binaries/schema-check.akiba/missing";
pub const CHECK_PARENT = "system/binaries/schema-check.akiba";
pub const CHECK_PATH = "source/" ++ CHECK_PARENT;
pub const CHECK_MANIFEST_SOURCE = "source/" ++ CHECK_MANIFEST;
pub const CHECK_BINARY_SOURCE = "source/" ++ CHECK_BINARY;
pub const DRIVER_PATH = "source/system/drivers/alternate.driver";
pub const DRIVER_MANIFEST = DRIVER_PATH ++ "/bundle.world";
pub const DRIVER_BINARY = DRIVER_PATH ++ "/binary";
pub const DRIVER_ROOT_FILE = "source/system/drivers/loose.driver";
pub const WRONG_PATH = "source/system/drivers/wrong.driver";
pub const WRONG_MANIFEST = WRONG_PATH ++ "/bundle.world";
pub const WRONG_BINARY = WRONG_PATH ++ "/binary";
pub const ABSENT_PATH = "source/system/binaries/absent.akiba";
pub const ABSENT_MANIFEST = ABSENT_PATH ++ "/bundle.world";
pub const GUI_PATH = "source/system/binaries/window.akiba";
pub const GUI_MANIFEST = GUI_PATH ++ "/bundle.world";
pub const GUI_BINARY = GUI_PATH ++ "/binary";
pub const CORRUPT_PATH = "source/system/binaries/corrupt.akiba";
pub const CORRUPT_MANIFEST = CORRUPT_PATH ++ "/bundle.world";
pub const CORRUPT_BINARY = CORRUPT_PATH ++ "/binary";
pub const LOOSE_ORDINARY = "source/system/binaries/raw";
pub const WRONG_ID = "wrong";
pub const ALTERNATE_ID = "alternate";
pub const ABSENT_ID = "absent";
pub const GUI_ID = "window";
pub const CORRUPT_ID = "corrupt";
pub const LOOSE_ID = "raw";
pub const LOOSE_DRIVER_ID = "loose";
