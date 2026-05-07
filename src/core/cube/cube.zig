const std = @import("std");

pub const geometry = @import("geometry.zig");
pub const solver = @import("solver.zig");
pub const state = @import("state.zig");
pub const types = @import("types.zig");

pub const Axis = types.Axis;
pub const Cubie = types.Cubie;
pub const Dir = types.Dir;
pub const Face = types.Face;
pub const Move = types.Move;
pub const SolutionMove = types.SolutionMove;
pub const SolverError = types.SolverError;
pub const Sticker = types.Sticker;
pub const Vec3i = types.Vec3i;

pub const Cube = state.Cube;
pub const Solver = solver.Solver;

pub const dirVec = geometry.dirVec;
pub const faceAxis = geometry.faceAxis;
pub const faceDir = geometry.faceDir;
pub const faceLayer = geometry.faceLayer;
pub const isInLayer = geometry.isInLayer;
pub const moveQuarter = geometry.moveQuarter;
pub const rotateCoord = geometry.rotateCoord;
pub const rotateDir = geometry.rotateDir;

test {
    std.testing.refAllDecls(@This());
}

test "move followed by inverse returns to solved" {
    inline for (.{ Face.up, .down, .left, .right, .front, .back }) |face| {
        var cube = Cube.initSolved();
        const move: Move = .{ .face = face };
        cube.applyMove(move);
        cube.applyMove(move.inverseOf());
        try std.testing.expect(cube.isSolved());
    }
}

test "solver returns inverse history and does not require returned moves to record history" {
    var cube = Cube.initSolved();
    const scramble = [_]Move{
        .{ .face = .up },
        .{ .face = .right },
        .{ .face = .front, .inverse = true },
        .{ .face = .down },
        .{ .face = .left, .inverse = true },
    };

    for (scramble) |move| cube.applyMove(move);

    const solution = try Solver.solve(cube, std.testing.allocator);
    defer std.testing.allocator.free(solution);

    try std.testing.expectEqual(scramble.len, solution.len);
    for (solution) |solution_move| {
        solution_move.applyTo(&cube, false);
    }

    try std.testing.expect(cube.isSolved());
    try std.testing.expectEqual(scramble.len, cube.history_len);
}

test "solver can solve shallow state without history" {
    var cube = Cube.initSolved();
    const scramble = [_]Move{
        .{ .face = .up },
        .{ .face = .right, .inverse = true },
        .{ .face = .front },
        .{ .face = .down },
    };

    for (scramble) |move| cube.applyMove(move);
    cube.history_len = 0;

    const solution = try Solver.solve(cube, std.testing.allocator);
    defer std.testing.allocator.free(solution);

    try std.testing.expect(solution.len > 0);
    for (solution) |solution_move| {
        solution_move.applyTo(&cube, false);
    }

    try std.testing.expect(cube.isSolved());
}

test "solver returns usable half turns from search" {
    var cube = Cube.initSolved();
    cube.applyMove(.{ .face = .front });
    cube.applyMove(.{ .face = .front });
    cube.history_len = 0;

    const solution = try Solver.solve(cube, std.testing.allocator);
    defer std.testing.allocator.free(solution);

    try std.testing.expectEqual(@as(usize, 1), solution.len);
    try std.testing.expectEqual(SolutionMove.Amount.half, solution[0].amount);

    solution[0].applyTo(&cube, false);
    try std.testing.expect(cube.isSolved());
}

test "solver rejects impossible sticker counts" {
    var cube = Cube.initSolved();
    cube.cubies[0].stickers[0] = .white;

    try std.testing.expectError(SolverError.InvalidCube, Solver.solve(cube, std.testing.allocator));
}

test "solver rejects duplicate cubie positions" {
    var cube = Cube.initSolved();
    cube.cubies[0].pos = cube.cubies[1].pos;

    try std.testing.expectError(SolverError.InvalidCube, Solver.solve(cube, std.testing.allocator));
}

test "solver rejects out of range cubie positions" {
    var cube = Cube.initSolved();
    cube.cubies[0].pos.x = 2;

    try std.testing.expectError(SolverError.InvalidCube, Solver.solve(cube, std.testing.allocator));
}

test "solver rejects hidden face stickers" {
    var cube = Cube.initSolved();
    const internal_pos = cube.cubies[13].pos;
    cube.cubies[13].pos = cube.cubies[16].pos;
    cube.cubies[16].pos = internal_pos;

    try std.testing.expectError(SolverError.InvalidCube, Solver.solve(cube, std.testing.allocator));
}

test "solution move applies quarter turns consistently" {
    inline for (.{ SolutionMove.Amount.cw, .half, .ccw }) |amount| {
        var cube = Cube.initSolved();
        const solution_move = SolutionMove{ .face = .front, .amount = amount };

        solution_move.applyTo(&cube, false);
        for (0..4 - solution_move.quarterTurns()) |_| {
            cube.applyMoveNoHistory(solution_move.toMove());
        }

        try std.testing.expect(cube.isSolved());
    }
}

test "four turns returns to solved" {
    inline for (.{ Face.up, .down, .left, .right, .front, .back }) |face| {
        var cube = Cube.initSolved();
        for (0..4) |_| cube.applyMove(.{ .face = face });
        try std.testing.expect(cube.isSolved());
    }
}

test "scramble preserves sticker counts and reset clears history" {
    var cube = Cube.initSolved();
    var counts = [_]usize{0} ** 7;
    var seed: u64 = 1234;
    var previous: ?Move = null;

    for (0..25) |_| {
        const move = Cube.scrambleMove(&seed, previous);
        cube.applyMove(move);
        previous = move;
    }

    for (cube.cubies) |cubie| {
        for (cubie.stickers) |sticker| counts[@intFromEnum(sticker)] += 1;
    }

    try std.testing.expectEqual(@as(usize, 108), counts[@intFromEnum(Sticker.none)]);
    inline for (.{ Sticker.white, Sticker.yellow, Sticker.red, Sticker.orange, Sticker.blue, Sticker.green }) |sticker| {
        try std.testing.expectEqual(@as(usize, 9), counts[@intFromEnum(sticker)]);
    }

    cube.reset();
    try std.testing.expect(cube.isSolved());
    try std.testing.expectEqual(@as(usize, 0), cube.history_len);
}
