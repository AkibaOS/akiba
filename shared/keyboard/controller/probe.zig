//! Confirm And Enable A Firmware Advertised First PS2 Port

const wire = @import("shared").keyboard.constants.wire;

const Source = @import("shared").keyboard.types.io.Source;

pub fn start(advertised: bool, source: Source) bool {
    if (!advertised or !send(source, wire.DISABLE_FIRST) or !inputReady(source) or !drain(source)) return false;
    if (!send(source, wire.TEST_FIRST) or reply(source) != wire.PORT_WORKING) return false;
    if (!send(source, wire.ENABLE_FIRST)) return false;
    var verified = false;
    defer if (!verified) {
        _ = send(source, wire.DISABLE_FIRST);
    };
    if (!inputReady(source) or !drain(source) or !keyboardEcho(source)) return false;
    if (!send(source, wire.DISABLE_FIRST) or !inputReady(source) or !drain(source)) return false;
    if (!send(source, wire.READ_CONFIGURATION)) return false;
    const configuration = reply(source) orelse return false;
    if (!send(source, wire.WRITE_CONFIGURATION) or !inputReady(source)) return false;
    source.Write(source.Context, configuration | wire.FIRST_INTERRUPT);
    verified = send(source, wire.ENABLE_FIRST) and inputReady(source);
    return verified;
}

fn keyboardEcho(source: Source) bool {
    for (0..wire.ECHO_ATTEMPTS) |_| {
        if (!inputReady(source)) return false;
        source.Write(source.Context, wire.KEYBOARD_ECHO);
        for (0..wire.POLL_LIMIT) |_| {
            const status = source.Status(source.Context);
            if (status == wire.NOT_PRESENT) return false;
            if (status & wire.OUTPUT_FULL == 0) continue;
            const value = source.Read(source.Context);
            if (status & (wire.AUXILIARY | wire.OUTPUT_ERROR) != 0) continue;
            if (value == wire.KEYBOARD_ECHO) return true;
            if (value == wire.KEYBOARD_RESEND) break;
        } else return false;
    }
    return false;
}

fn send(source: Source, value: u8) bool {
    if (!inputReady(source)) return false;
    source.Command(source.Context, value);
    return true;
}

fn inputReady(source: Source) bool {
    for (0..wire.POLL_LIMIT) |_| {
        const status = source.Status(source.Context);
        if (status == wire.NOT_PRESENT) return false;
        if (status & wire.INPUT_FULL == 0) return true;
    }
    return false;
}

fn drain(source: Source) bool {
    for (0..wire.POLL_LIMIT) |_| {
        const status = source.Status(source.Context);
        if (status == wire.NOT_PRESENT) return false;
        if (status & wire.OUTPUT_FULL == 0) return true;
        _ = source.Read(source.Context);
    }
    return false;
}

fn reply(source: Source) ?u8 {
    for (0..wire.POLL_LIMIT) |_| {
        const status = source.Status(source.Context);
        if (status == wire.NOT_PRESENT) return null;
        if (status & wire.OUTPUT_FULL == 0) continue;
        const value = source.Read(source.Context);
        if (status & wire.AUXILIARY != 0) continue;
        return if (status & wire.OUTPUT_ERROR == 0) value else null;
    }
    return null;
}
