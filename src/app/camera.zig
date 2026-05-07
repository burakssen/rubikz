const std = @import("std");
const core = @import("core");

const rl = core.platform.rl;

const default_yaw: f32 = -0.72;
const default_pitch: f32 = 0.55;
const default_distance: f32 = 8.0;
const orbit_speed: f32 = 0.008;
const zoom_speed: f32 = 0.65;
const min_pitch: f32 = -1.15;
const max_pitch: f32 = 1.15;
const min_distance: f32 = 4.4;
const max_distance: f32 = 13.0;

pub fn init(self: anytype) void {
    self.camera_yaw = default_yaw;
    self.camera_pitch = default_pitch;
    self.camera_distance = default_distance;
    update(self);
}

pub fn updateInput(self: anytype) void {
    if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_RIGHT) or rl.IsMouseButtonDown(rl.MOUSE_BUTTON_MIDDLE)) {
        const delta = rl.GetMouseDelta();
        self.camera_yaw -= delta.x * orbit_speed;
        self.camera_pitch = rl.Clamp(self.camera_pitch + delta.y * orbit_speed, min_pitch, max_pitch);
    }

    const wheel = rl.GetMouseWheelMove();
    if (wheel != 0) {
        self.camera_distance = rl.Clamp(self.camera_distance - wheel * zoom_speed, min_distance, max_distance);
    }

    update(self);
}

pub fn update(self: anytype) void {
    const cos_pitch = @cos(self.camera_pitch);
    const target = rl.Vector3{ .x = 0, .y = 0, .z = 0 };
    self.camera = .{
        .position = .{
            .x = target.x + self.camera_distance * cos_pitch * @sin(self.camera_yaw),
            .y = target.y + self.camera_distance * @sin(self.camera_pitch),
            .z = target.z + self.camera_distance * cos_pitch * @cos(self.camera_yaw),
        },
        .target = target,
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45,
        .projection = rl.CAMERA_PERSPECTIVE,
    };
}

test {
    std.testing.refAllDecls(@This());
}
