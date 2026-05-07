const std = @import("std");
const core = @import("core");

const cube = core.cube;
const rl = core.platform.rl;

pub fn draw(self: anytype) void {
    const text_color = rl.Color{ .r = 222, .g = 226, .b = 232, .a = 255 };
    rl.DrawText("U D L R F B: turn   Shift: inverse   S: scramble   Space: solve   0/Backspace: reset", 18, 18, 20, text_color);
    rl.DrawText("Left-drag a sticker: turn face   Right/middle-drag: orbit   Wheel: zoom", 18, 44, 18, .{ .r = 155, .g = 164, .b = 178, .a = 255 });

    if (self.session.active) |animation| {
        rl.DrawText("Move", 18, 76, 18, .{ .r = 155, .g = 164, .b = 178, .a = 255 });
        rl.DrawText(moveText(animation.move), 75, 74, 24, text_color);
    } else if (self.session.last_move) |move| {
        rl.DrawText("Last", 18, 76, 18, .{ .r = 155, .g = 164, .b = 178, .a = 255 });
        rl.DrawText(moveText(move), 75, 74, 24, text_color);
    }

    switch (self.session.solve_status) {
        .idle => {},
        .queued => {
            var buffer: [32]u8 = undefined;
            const queued_text = std.fmt.bufPrintZ(&buffer, "{d} turns", .{self.session.solve_move_count}) catch "queued";
            rl.DrawText("Solving", 18, 106, 18, .{ .r = 155, .g = 164, .b = 178, .a = 255 });
            rl.DrawText(queued_text, 95, 104, 24, text_color);
        },
        .solved => rl.DrawText("Solved", 18, 106, 24, .{ .r = 88, .g = 190, .b = 120, .a = 255 }),
        .invalid => rl.DrawText("Invalid cube", 18, 106, 24, .{ .r = 238, .g = 110, .b = 92, .a = 255 }),
        .unavailable => rl.DrawText("No solution available", 18, 106, 24, .{ .r = 238, .g = 190, .b = 92, .a = 255 }),
    }
}

fn moveText(move: cube.Move) [*:0]const u8 {
    return switch (move.face) {
        .up => if (move.inverse) "U'" else "U",
        .down => if (move.inverse) "D'" else "D",
        .left => if (move.inverse) "L'" else "L",
        .right => if (move.inverse) "R'" else "R",
        .front => if (move.inverse) "F'" else "F",
        .back => if (move.inverse) "B'" else "B",
    };
}
