//! Retain The Loader Supplied Launch Record Address

var address: u64 = 0;

pub fn install(value: u64) void {
    address = value;
}

pub fn location() u64 {
    return address;
}
