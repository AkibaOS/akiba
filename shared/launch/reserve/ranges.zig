//! Check Fixed ELF Ranges Against The Ordinary Launch Reservations

const ordinary = @import("shared").launch.constants.service.ordinary;

const Plan = @import("shared").elf.types.image.Plan;

pub fn requireOrdinary(image: *const Plan) error{ReservedLaunchRange}!void {
    for (image.Ranges) |range| {
        if ((range.Start < ordinary.STACK_END and ordinary.LOWER_GUARD < range.End) or
            (range.Start < ordinary.RECORD_END and ordinary.RECORD_BASE < range.End)) return error.ReservedLaunchRange;
    }
}
