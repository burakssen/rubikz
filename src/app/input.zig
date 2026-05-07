const core = @import("core");
const render = @import("render.zig");

const rl = core.platform.rl;

const scramble_len = 24;
const drag_threshold = 14.0;

pub fn updateKeyboard(self: anytype) void {
    const inverse = rl.IsKeyDown(rl.KEY_LEFT_SHIFT) or rl.IsKeyDown(rl.KEY_RIGHT_SHIFT);

    if (rl.IsKeyPressed(rl.KEY_U)) self.session.enqueueMove(.{ .face = .up, .inverse = inverse });
    if (rl.IsKeyPressed(rl.KEY_D)) self.session.enqueueMove(.{ .face = .down, .inverse = inverse });
    if (rl.IsKeyPressed(rl.KEY_L)) self.session.enqueueMove(.{ .face = .left, .inverse = inverse });
    if (rl.IsKeyPressed(rl.KEY_R)) self.session.enqueueMove(.{ .face = .right, .inverse = inverse });
    if (rl.IsKeyPressed(rl.KEY_F)) self.session.enqueueMove(.{ .face = .front, .inverse = inverse });
    if (rl.IsKeyPressed(rl.KEY_B)) self.session.enqueueMove(.{ .face = .back, .inverse = inverse });

    if (rl.IsKeyPressed(rl.KEY_SPACE)) self.session.enqueueSolution() catch {
        self.session.solve_status = .unavailable;
    };

    if (rl.IsKeyPressed(rl.KEY_S)) {
        const entropy: u64 = @intFromFloat(rl.GetTime() * 1000000.0);
        _ = self.session.enqueueScramble(scramble_len, entropy);
    }

    if (rl.IsKeyPressed(rl.KEY_ZERO) or rl.IsKeyPressed(rl.KEY_BACKSPACE)) {
        self.resetSession();
    }
}

pub fn updateMouse(self: anytype) void {
    if (self.session.active != null) return;

    if (rl.IsMouseButtonPressed(rl.MOUSE_BUTTON_LEFT)) {
        if (render.pickCubie(self)) |pick| {
            self.gesture = .{
                .pick = pick,
                .start_mouse = rl.GetMousePosition(),
            };
        }
    }

    if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_LEFT)) {
        if (self.gesture) |gesture| {
            const current = rl.GetMousePosition();
            const delta = rl.Vector2Subtract(current, gesture.start_mouse);
            if (rl.Vector2Length(delta) > drag_threshold) {
                self.session.enqueueMove(render.mouseMoveFromDrag(self.camera, gesture.pick.face, gesture.pick.point, delta));
                self.gesture = null;
            }
        }
    }

    if (rl.IsMouseButtonReleased(rl.MOUSE_BUTTON_LEFT)) {
        self.gesture = null;
    }
}
