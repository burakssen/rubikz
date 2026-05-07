pub const Face = enum(u8) {
    up,
    down,
    left,
    right,
    front,
    back,
};

pub const Sticker = enum(u8) {
    none,
    white,
    yellow,
    red,
    orange,
    blue,
    green,
};

pub const Dir = enum(u8) {
    px,
    nx,
    py,
    ny,
    pz,
    nz,
};

pub const Axis = enum {
    x,
    y,
    z,
};

pub const Vec3i = struct {
    x: i8,
    y: i8,
    z: i8,
};

pub const Cubie = struct {
    pos: Vec3i,
    stickers: [6]Sticker,
};

pub const Move = struct {
    face: Face,
    inverse: bool = false,

    pub fn notation(self: Move) []const u8 {
        return switch (self.face) {
            .up => if (self.inverse) "U'" else "U",
            .down => if (self.inverse) "D'" else "D",
            .left => if (self.inverse) "L'" else "L",
            .right => if (self.inverse) "R'" else "R",
            .front => if (self.inverse) "F'" else "F",
            .back => if (self.inverse) "B'" else "B",
        };
    }

    pub fn inverseOf(self: Move) Move {
        return .{ .face = self.face, .inverse = !self.inverse };
    }
};

pub const SolutionMove = struct {
    pub const Amount = enum {
        cw,
        half,
        ccw,
    };

    face: Face,
    amount: Amount,

    pub fn fromMove(move: Move) SolutionMove {
        return .{
            .face = move.face,
            .amount = if (move.inverse) .ccw else .cw,
        };
    }

    pub fn toMove(self: SolutionMove) Move {
        return .{
            .face = self.face,
            .inverse = self.amount == .ccw,
        };
    }

    pub fn quarterTurns(self: SolutionMove) usize {
        return switch (self.amount) {
            .cw, .ccw => 1,
            .half => 2,
        };
    }

    pub fn applyTo(self: SolutionMove, cube: anytype, record_history: bool) void {
        const move = self.toMove();
        for (0..self.quarterTurns()) |_| {
            if (record_history) {
                cube.applyMove(move);
            } else {
                cube.applyMoveNoHistory(move);
            }
        }
    }
};

pub const SolverError = error{
    InvalidCube,
    SearchExhausted,
};
