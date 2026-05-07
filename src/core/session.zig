const std = @import("std");
const cube = @import("cube/cube.zig");

pub const queue_capacity = 1024;
pub const initial_scramble_seed: u64 = 0x9e3779b97f4a7c15;

pub const Animation = struct {
    move: cube.Move,
    record_history: bool = true,
    elapsed: f32 = 0,
    duration: f32 = 0.2,
};

pub const SolveStatus = enum {
    idle,
    queued,
    solved,
    invalid,
    unavailable,
};

pub const Session = struct {
    allocator: std.mem.Allocator,
    cube: cube.Cube,
    queue: [queue_capacity]cube.Move,
    queue_record_history: [queue_capacity]bool,
    queue_len: usize,
    active: ?Animation,
    last_move: ?cube.Move,
    scramble_seed: u64,
    solve_status: SolveStatus,
    solve_move_count: usize,

    pub fn init(allocator: std.mem.Allocator) Session {
        return .{
            .allocator = allocator,
            .cube = cube.Cube.initSolved(),
            .queue = undefined,
            .queue_record_history = undefined,
            .queue_len = 0,
            .active = null,
            .last_move = null,
            .scramble_seed = initial_scramble_seed,
            .solve_status = .idle,
            .solve_move_count = 0,
        };
    }

    pub fn reset(self: *Session) void {
        const allocator = self.allocator;
        self.* = init(allocator);
    }

    pub fn updateAnimation(self: *Session, dt: f32) void {
        if (self.active == null and self.queue_len > 0) {
            self.active = self.popAnimation();
        }

        if (self.active) |*animation| {
            animation.elapsed += dt;
            if (animation.elapsed >= animation.duration) {
                const finished = animation.move;
                if (animation.record_history) {
                    self.cube.applyMove(finished);
                } else {
                    self.cube.applyMoveNoHistory(finished);
                }
                self.last_move = finished;
                self.active = null;
                if (!animation.record_history and self.queue_len == 0 and self.cube.isSolved()) {
                    self.cube.history_len = 0;
                    self.solve_status = .solved;
                    self.solve_move_count = 0;
                }
            }
        }
    }

    pub fn enqueueMove(self: *Session, move: cube.Move) void {
        _ = self.enqueueMoveRecord(move, true);
        self.solve_status = .idle;
    }

    pub fn enqueueScramble(self: *Session, count: usize, entropy: u64) usize {
        if (self.scramble_seed == initial_scramble_seed) {
            self.scramble_seed ^= entropy;
        }

        var previous: ?cube.Move = null;
        var enqueued: usize = 0;
        for (0..count) |_| {
            const move = cube.Cube.scrambleMove(&self.scramble_seed, previous);
            if (!self.enqueueMoveRecord(move, true)) break;
            self.solve_status = .idle;
            previous = move;
            enqueued += 1;
        }
        return enqueued;
    }

    pub fn enqueueSolution(self: *Session) !void {
        if (self.active != null or self.queue_len != 0) return;

        const solution = cube.Solver.solve(self.cube, self.allocator) catch |err| switch (err) {
            cube.SolverError.InvalidCube => {
                self.solve_status = .invalid;
                self.solve_move_count = 0;
                return;
            },
            cube.SolverError.SearchExhausted => {
                self.solve_status = .unavailable;
                self.solve_move_count = 0;
                return;
            },
            error.OutOfMemory => return error.OutOfMemory,
        };
        defer self.allocator.free(solution);

        if (solution.len == 0) {
            self.solve_status = .solved;
            self.solve_move_count = 0;
            return;
        }

        var expanded_len: usize = 0;
        for (solution) |solution_move| {
            expanded_len += solution_move.quarterTurns();
        }

        if (expanded_len > self.queue.len - self.queue_len) {
            self.solve_status = .unavailable;
            self.solve_move_count = 0;
            return;
        }

        for (solution) |solution_move| {
            const move = solution_move.toMove();
            for (0..solution_move.quarterTurns()) |_| {
                const queued = self.enqueueMoveRecord(move, false);
                std.debug.assert(queued);
            }
        }

        self.solve_move_count = expanded_len;
        self.solve_status = .queued;
    }

    fn enqueueMoveRecord(self: *Session, move: cube.Move, record_history: bool) bool {
        if (self.queue_len >= self.queue.len) return false;
        self.queue[self.queue_len] = move;
        self.queue_record_history[self.queue_len] = record_history;
        self.queue_len += 1;
        return true;
    }

    fn popAnimation(self: *Session) Animation {
        const move = self.queue[0];
        const record_history = self.queue_record_history[0];
        std.mem.copyForwards(cube.Move, self.queue[0 .. self.queue_len - 1], self.queue[1..self.queue_len]);
        std.mem.copyForwards(bool, self.queue_record_history[0 .. self.queue_len - 1], self.queue_record_history[1..self.queue_len]);
        self.queue_len -= 1;
        return .{ .move = move, .record_history = record_history };
    }
};

test "session enqueueing and completing a move applies it" {
    var session = Session.init(std.testing.allocator);

    session.enqueueMove(.{ .face = .up });
    try std.testing.expectEqual(@as(usize, 1), session.queue_len);

    session.updateAnimation(1.0);
    try std.testing.expect(session.active == null);
    try std.testing.expectEqual(cube.Face.up, session.last_move.?.face);
    try std.testing.expect(!session.cube.isSolved());
}

test "session reset clears transient state" {
    var session = Session.init(std.testing.allocator);

    session.enqueueMove(.{ .face = .front });
    session.updateAnimation(0.1);
    session.solve_status = .queued;
    session.solve_move_count = 1;
    session.reset();

    try std.testing.expect(session.cube.isSolved());
    try std.testing.expectEqual(@as(usize, 0), session.queue_len);
    try std.testing.expect(session.active == null);
    try std.testing.expect(session.last_move == null);
    try std.testing.expectEqual(SolveStatus.idle, session.solve_status);
    try std.testing.expectEqual(@as(usize, 0), session.solve_move_count);
}

test "session scramble enqueues requested moves without consecutive faces" {
    var session = Session.init(std.testing.allocator);

    const count = session.enqueueScramble(24, 1234);
    try std.testing.expectEqual(@as(usize, 24), count);
    try std.testing.expectEqual(@as(usize, 24), session.queue_len);

    for (session.queue[1..session.queue_len], 1..) |move, index| {
        try std.testing.expect(move.face != session.queue[index - 1].face);
    }
}

test "session solution queues non-history moves and marks solved" {
    var session = Session.init(std.testing.allocator);

    session.enqueueMove(.{ .face = .up });
    session.updateAnimation(1.0);
    try session.enqueueSolution();

    try std.testing.expectEqual(SolveStatus.queued, session.solve_status);
    try std.testing.expectEqual(@as(usize, 1), session.solve_move_count);
    while (session.queue_len > 0 or session.active != null) {
        session.updateAnimation(1.0);
    }

    try std.testing.expect(session.cube.isSolved());
    try std.testing.expectEqual(SolveStatus.solved, session.solve_status);
    try std.testing.expectEqual(@as(usize, 0), session.cube.history_len);
}
