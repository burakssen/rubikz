const std = @import("std");
const App = @import("app");
const wasm_panic = @import("wasm_panic");

pub const panic = wasm_panic.panic;

pub fn main() void {
    const allocator = std.heap.c_allocator;
    var app = App.init(allocator) catch @trap();
    defer app.deinit();

    app.run() catch @trap();
}
