const std = @import("std");
const geometry = @import("geometry.zig");
const state = @import("state.zig");
const types = @import("types.zig");
const validation = @import("validation.zig");

pub const Axis = types.Axis;
pub const Cube = state.Cube;
pub const Face = types.Face;
pub const SolutionMove = types.SolutionMove;
pub const SolverError = types.SolverError;
pub const Sticker = types.Sticker;

pub const Solver = struct {
    pub fn solve(cube: Cube, allocator: std.mem.Allocator) ![]SolutionMove {
        if (!validation.hasValidCubeState(cube)) return SolverError.InvalidCube;
        if (cube.isSolved()) return allocator.alloc(SolutionMove, 0);

        if (try solveFromHistory(cube, allocator)) |moves| return moves;
        return solveBySearch(cube, allocator) catch |err| switch (err) {
            SolverError.SearchExhausted => SolverError.SearchExhausted,
            else => err,
        };
    }

    fn solveFromHistory(cube: Cube, allocator: std.mem.Allocator) !?[]SolutionMove {
        if (cube.history_len == 0) return null;

        var moves = try allocator.alloc(SolutionMove, cube.history_len);
        errdefer allocator.free(moves);
        var check = cube;
        check.history_len = 0;

        for (0..cube.history_len) |i| {
            const move = cube.history[cube.history_len - 1 - i].inverseOf();
            moves[i] = SolutionMove.fromMove(move);
            check.applyMoveNoHistory(move);
        }

        if (!check.isSolved()) {
            allocator.free(moves);
            return null;
        }
        return moves;
    }

    fn solveBySearch(cube: Cube, allocator: std.mem.Allocator) ![]SolutionMove {
        var search = Search{
            .start = cube,
            .path = undefined,
        };

        var depth: usize = 0;
        while (depth <= Search.max_depth) : (depth += 1) {
            if (search.dfs(cube, depth, depth, null, null)) {
                const moves = try allocator.alloc(SolutionMove, depth);
                errdefer allocator.free(moves);
                for (moves, 0..) |*solution_move, i| {
                    solution_move.* = search.path[i];
                }
                return moves;
            }
        }

        return SolverError.SearchExhausted;
    }
};

const Search = struct {
    const max_depth = 10;
    const faces = [_]Face{ .up, .down, .left, .right, .front, .back };
    const turns = [_]SolutionMove.Amount{ .cw, .half, .ccw };

    start: Cube,
    path: [max_depth]SolutionMove,

    fn dfs(self: *Search, cube: Cube, depth: usize, remaining: usize, previous_face: ?Face, previous_axis: ?Axis) bool {
        _ = self.start;
        if (cube.isSolved()) return true;
        if (remaining == 0) return false;
        if (lowerBound(cube) > remaining) return false;

        for (faces) |face| {
            const axis = geometry.faceAxis(face);
            if (previous_face != null and previous_face.? == face) continue;
            if (previous_axis != null and previous_axis.? == axis and previous_face != null and @intFromEnum(face) < @intFromEnum(previous_face.?)) continue;

            for (turns) |turn| {
                var next = cube;
                next.history_len = 0;
                const solution_move = SolutionMove{ .face = face, .amount = turn };
                solution_move.applyTo(&next, false);

                self.path[depth - remaining] = solution_move;
                if (self.dfs(next, depth, remaining - 1, face, axis)) return true;
            }
        }

        return false;
    }

    fn lowerBound(cube: Cube) usize {
        var misplaced: usize = 0;
        const solved = Cube.initSolved();
        for (solved.cubies) |expected| {
            const actual = cube.findAt(expected.pos) orelse return max_depth + 1;
            if (!std.mem.eql(Sticker, actual.stickers[0..], expected.stickers[0..])) misplaced += 1;
        }
        return (misplaced + 7) / 8;
    }
};
