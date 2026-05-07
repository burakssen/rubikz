const std = @import("std");
const state = @import("state.zig");
const types = @import("types.zig");

pub const Cube = state.Cube;
pub const Dir = types.Dir;
pub const Sticker = types.Sticker;
pub const Vec3i = types.Vec3i;

pub fn hasValidCubeState(cube: Cube) bool {
    if (!hasValidStickerCounts(cube)) return false;

    const solved = Cube.initSolved();
    var seen = [_]bool{false} ** Cube.cubie_count;
    var occupied = [_]bool{false} ** Cube.cubie_count;

    for (cube.cubies) |cubie| {
        const pos_index = positionIndex(cubie.pos) orelse return false;
        if (occupied[pos_index]) return false;
        occupied[pos_index] = true;
        if (!stickersMatchPosition(cubie.pos, cubie.stickers)) return false;

        var match_index: ?usize = null;
        for (solved.cubies, 0..) |solved_cubie, index| {
            if (sameStickerSet(cubie.stickers, solved_cubie.stickers)) {
                match_index = index;
                break;
            }
        }

        const index = match_index orelse return false;
        if (seen[index]) return false;
        seen[index] = true;
    }

    return true;
}

fn hasValidStickerCounts(cube: Cube) bool {
    var counts = [_]usize{0} ** 7;
    for (cube.cubies) |cubie| {
        for (cubie.stickers) |sticker| {
            counts[@intFromEnum(sticker)] += 1;
        }
    }

    if (counts[@intFromEnum(Sticker.none)] != 108) return false;
    inline for (.{ Sticker.white, Sticker.yellow, Sticker.red, Sticker.orange, Sticker.blue, Sticker.green }) |sticker| {
        if (counts[@intFromEnum(sticker)] != 9) return false;
    }
    return true;
}

fn positionIndex(pos: Vec3i) ?usize {
    if (pos.x < -1 or pos.x > 1) return null;
    if (pos.y < -1 or pos.y > 1) return null;
    if (pos.z < -1 or pos.z > 1) return null;

    const x: usize = @intCast(pos.x + 1);
    const y: usize = @intCast(pos.y + 1);
    const z: usize = @intCast(pos.z + 1);
    return x * 9 + y * 3 + z;
}

fn stickersMatchPosition(pos: Vec3i, stickers: [6]Sticker) bool {
    inline for ([_]Dir{ .px, .nx, .py, .ny, .pz, .nz }) |dir| {
        const sticker = stickers[@intFromEnum(dir)];
        const visible = switch (dir) {
            .px => pos.x == 1,
            .nx => pos.x == -1,
            .py => pos.y == 1,
            .ny => pos.y == -1,
            .pz => pos.z == 1,
            .nz => pos.z == -1,
        };

        if (visible) {
            if (sticker == .none) return false;
        } else {
            if (sticker != .none) return false;
        }
    }

    return true;
}

fn sameStickerSet(a: [6]Sticker, b: [6]Sticker) bool {
    var a_counts = [_]usize{0} ** 7;
    var b_counts = [_]usize{0} ** 7;
    for (a) |sticker| a_counts[@intFromEnum(sticker)] += 1;
    for (b) |sticker| b_counts[@intFromEnum(sticker)] += 1;
    return std.mem.eql(usize, a_counts[0..], b_counts[0..]);
}
