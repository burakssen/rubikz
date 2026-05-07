const std = @import("std");
const camera_mod = @import("camera.zig");
const core = @import("core");
const hud = @import("hud.zig");
const input = @import("input.zig");
const render = @import("render.zig");
const types = @import("types.zig");
const wasm_panic = @import("wasm_panic");

pub const panic = wasm_panic.panic;

const emscripten = @cImport({
    @cInclude("emscripten.h");
});

const rl = core.platform.rl;
const App = @This();

const window_width = 1280;
const window_height = 720;

allocator: std.mem.Allocator,
session: core.Session,
camera: rl.Camera3D,
camera_yaw: f32,
camera_pitch: f32,
camera_distance: f32,
gesture: ?types.Gesture,

pub fn init(allocator: std.mem.Allocator) !*App {
    const app = try allocator.create(App);

    app.* = .{
        .allocator = allocator,
        .session = core.Session.init(allocator),
        .camera = undefined,
        .camera_yaw = undefined,
        .camera_pitch = undefined,
        .camera_distance = undefined,
        .gesture = null,
    };

    rl.SetConfigFlags(rl.FLAG_WINDOW_RESIZABLE | rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(window_width, window_height, "Rubikz");
    rl.SetTargetFPS(60);
    camera_mod.init(app);

    return app;
}

pub fn deinit(self: *App) void {
    rl.CloseWindow();
    self.allocator.destroy(self);
}

pub fn run(self: *App) !void {
    while (!rl.WindowShouldClose()) {
        self.update();
        self.draw();
    }
}

pub fn resetSession(self: *App) void {
    self.session.reset();
    self.gesture = null;
}

fn update(self: *App) void {
    const dt = rl.GetFrameTime();

    camera_mod.updateInput(self);
    input.updateKeyboard(self);
    input.updateMouse(self);
    self.session.updateAnimation(dt);
}

fn draw(self: *App) void {
    rl.BeginDrawing();
    defer rl.EndDrawing();

    rl.ClearBackground(.{ .r = 18, .g = 20, .b = 24, .a = 255 });

    rl.BeginMode3D(self.camera);
    render.drawCube(self);
    rl.EndMode3D();

    hud.draw(self);
}

test {
    std.testing.refAllDecls(@This());
}
