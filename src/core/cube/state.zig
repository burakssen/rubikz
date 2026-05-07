const std = @import("std");
const geometry = @import("geometry.zig");
const types = @import("types.zig");

pub const Cubie = types.Cubie;
pub const Dir = types.Dir;
pub const Move = types.Move;
pub const Sticker = types.Sticker;
pub const Vec3i = types.Vec3i;

pub const Cube = struct {
    pub const cubie_count = 27;
    pub const max_history = 512;

    cubies: [cubie_count]Cubie,
    history: [max_history]Move = undefined,
    history_len: usize = 0,

    pub fn initSolved() Cube {
        var cube: Cube = undefined;
        cube.history_len = 0;

        var index: usize = 0;
        var x: i8 = -1;
        while (x <= 1) : (x += 1) {
            var y: i8 = -1;
            while (y <= 1) : (y += 1) {
                var z: i8 = -1;
                while (z <= 1) : (z += 1) {
                    var stickers = [_]Sticker{.none} ** 6;
                    if (x == 1) stickers[@intFromEnum(Dir.px)] = .red;
                    if (x == -1) stickers[@intFromEnum(Dir.nx)] = .orange;
                    if (y == 1) stickers[@intFromEnum(Dir.py)] = .white;
                    if (y == -1) stickers[@intFromEnum(Dir.ny)] = .yellow;
                    if (z == 1) stickers[@intFromEnum(Dir.pz)] = .green;
                    if (z == -1) stickers[@intFromEnum(Dir.nz)] = .blue;

                    cube.cubies[index] = .{
                        .pos = .{ .x = x, .y = y, .z = z },
                        .stickers = stickers,
                    };
                    index += 1;
                }
            }
        }

        return cube;
    }

    pub fn reset(self: *Cube) void {
        self.* = initSolved();
    }

    pub fn applyMove(self: *Cube, move: Move) void {
        self.applyMoveRecord(move, true);
    }

    pub fn applyMoveNoHistory(self: *Cube, move: Move) void {
        self.applyMoveRecord(move, false);
    }

    fn applyMoveRecord(self: *Cube, move: Move, record: bool) void {
        const axis = geometry.faceAxis(move.face);
        const layer = geometry.faceLayer(move.face);
        const quarter = geometry.moveQuarter(move);

        for (&self.cubies) |*cubie| {
            if (!geometry.isInLayer(cubie.pos, axis, layer)) continue;
            cubie.pos = geometry.rotateCoord(cubie.pos, axis, quarter);
            cubie.stickers = geometry.rotateStickers(cubie.stickers, axis, quarter);
        }

        if (record and self.history_len < max_history) {
            self.history[self.history_len] = move;
            self.history_len += 1;
        }
    }

    pub fn isSolved(self: Cube) bool {
        const solved = initSolved();
        for (solved.cubies) |expected| {
            const actual = self.findAt(expected.pos) orelse return false;
            if (!std.mem.eql(Sticker, actual.stickers[0..], expected.stickers[0..])) return false;
        }
        return true;
    }

    pub fn scrambleMove(seed: *u64, previous: ?Move) Move {
        var face: types.Face = undefined;
        while (true) {
            seed.* = seed.* *% 6364136223846793005 +% 1442695040888963407;
            face = @enumFromInt(@as(u3, @truncate(seed.* >> 32)) % 6);
            if (previous == null or previous.?.face != face) break;
        }

        seed.* = seed.* *% 2862933555777941757 +% 3037000493;
        return .{
            .face = face,
            .inverse = ((seed.* >> 63) & 1) == 1,
        };
    }

    pub fn findAt(self: Cube, pos: Vec3i) ?Cubie {
        for (self.cubies) |cubie| {
            if (cubie.pos.x == pos.x and cubie.pos.y == pos.y and cubie.pos.z == pos.z) return cubie;
        }
        return null;
    }
};
