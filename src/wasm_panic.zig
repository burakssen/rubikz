const std = @import("std");

pub const panic = std.debug.FullPanic(trapPanic);

fn trapPanic(msg: []const u8, ret_addr: ?usize) noreturn {
    _ = msg;
    _ = ret_addr;
    @trap();
}
