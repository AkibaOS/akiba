//! ACPI Root And Fixed Table Fields For The Legacy Input Controller

pub const RSDP_SIGNATURE = "RSD PTR ";
pub const RSDT_SIGNATURE = "RSDT";
pub const XSDT_SIGNATURE = "XSDT";
pub const FADT_SIGNATURE = "FACP";
pub const RSDP_BASE_BYTES = 20;
pub const RSDP_EXTENDED_BYTES = 36;
pub const RSDP_REVISION = 15;
pub const ACPI_TWO_REVISION = 2;
pub const RSDP_RSDT = 16;
pub const RSDP_LENGTH = 20;
pub const RSDP_XSDT = 24;
pub const HEADER_BYTES = 36;
pub const HEADER_LENGTH = 4;
pub const HEADER_REVISION = 8;
pub const FADT_ARCHITECTURE = 109;
pub const FADT_ARCHITECTURE_REVISION = 3;
pub const I8042: u16 = 1 << 1;
