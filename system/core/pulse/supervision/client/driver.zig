//! Confirm The Live Protocol And Device Assignment Of A Started Driver

const inventory = @import("pulse").supervision.client.inventory;
const invoke = @import("shared").invocation.call.native;
const lease = @import("sdk").device.lease;
const protocol = @import("sdk").device.constants.messages;

const Call = @import("sdk").postman.types.call.Call;
const Header = @import("sdk").postman.types.letter.Header;
const Interface = @import("sdk").device.types.contract.Interface;
const Offer = @import("sdk").device.types.offer.Offer;
const Result = @import("sdk").invocation.types.protocol.Result;
const Status = @import("sdk").invocation.types.protocol.Status;

pub fn ready(identifier: u64, instance: u64, interface: Interface, ticks: u64) bool {
    return offered(identifier, interface, ticks) and inventory.assignedTo(instance, identifier, interface);
}

pub fn offered(identifier: u64, interface: Interface, ticks: u64) bool {
    var header: Header = undefined;
    var offer: Offer = undefined;
    const descriptor: Call = .{
        .Destination = identifier,
        .Type = protocol.QUERY,
        .Request = 0,
        .RequestLength = 0,
        .Reply = @intFromPtr(&offer),
        .ReplyCapacity = @sizeOf(Offer),
        .Metadata = @intFromPtr(&header),
    };
    const response = invoke.call(.CallTimed, @intFromPtr(&descriptor), ticks, 0, 0);
    return accepts(identifier, interface, response, &header, &offer);
}

pub fn accepts(identifier: u64, interface: Interface, response: Result, header: *const Header, offer: *const Offer) bool {
    return response.Status == @intFromEnum(Status.Success) and response.Value == @sizeOf(Offer) and
        header.Sender == identifier and header.Type == protocol.OFFER and header.Length == @sizeOf(Offer) and
        header.ReplyTicket == 0 and lease.matches(offer.*, interface);
}
