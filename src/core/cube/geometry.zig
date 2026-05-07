const types = @import("types.zig");

pub const Axis = types.Axis;
pub const Dir = types.Dir;
pub const Face = types.Face;
pub const Move = types.Move;
pub const Sticker = types.Sticker;
pub const Vec3i = types.Vec3i;

pub fn faceAxis(face: Face) Axis {
    return switch (face) {
        .left, .right => .x,
        .up, .down => .y,
        .front, .back => .z,
    };
}

pub fn faceLayer(face: Face) i8 {
    return switch (face) {
        .right, .up, .front => 1,
        .left, .down, .back => -1,
    };
}

pub fn faceDir(face: Face) Dir {
    return switch (face) {
        .right => .px,
        .left => .nx,
        .up => .py,
        .down => .ny,
        .front => .pz,
        .back => .nz,
    };
}

pub fn isInLayer(pos: Vec3i, axis: Axis, layer: i8) bool {
    return switch (axis) {
        .x => pos.x == layer,
        .y => pos.y == layer,
        .z => pos.z == layer,
    };
}

pub fn moveQuarter(move: Move) i8 {
    const base: i8 = switch (move.face) {
        .up => 1,
        .down => -1,
        .left => -1,
        .right => 1,
        .front => -1,
        .back => 1,
    };
    return if (move.inverse) -base else base;
}

pub fn rotateCoord(pos: Vec3i, axis: Axis, quarter: i8) Vec3i {
    return switch (axis) {
        .x => if (quarter > 0)
            .{ .x = pos.x, .y = -pos.z, .z = pos.y }
        else
            .{ .x = pos.x, .y = pos.z, .z = -pos.y },
        .y => if (quarter > 0)
            .{ .x = pos.z, .y = pos.y, .z = -pos.x }
        else
            .{ .x = -pos.z, .y = pos.y, .z = pos.x },
        .z => if (quarter > 0)
            .{ .x = -pos.y, .y = pos.x, .z = pos.z }
        else
            .{ .x = pos.y, .y = -pos.x, .z = pos.z },
    };
}

pub fn rotateStickers(stickers: [6]Sticker, axis: Axis, quarter: i8) [6]Sticker {
    var rotated = [_]Sticker{.none} ** 6;
    for (stickers, 0..) |sticker, i| {
        if (sticker == .none) continue;
        const dir: Dir = @enumFromInt(i);
        const next = rotateDir(dir, axis, quarter);
        rotated[@intFromEnum(next)] = sticker;
    }
    return rotated;
}

pub fn rotateDir(dir: Dir, axis: Axis, quarter: i8) Dir {
    const v = dirVec(dir);
    const r = rotateCoord(v, axis, quarter);
    return vecDir(r);
}

pub fn dirVec(dir: Dir) Vec3i {
    return switch (dir) {
        .px => .{ .x = 1, .y = 0, .z = 0 },
        .nx => .{ .x = -1, .y = 0, .z = 0 },
        .py => .{ .x = 0, .y = 1, .z = 0 },
        .ny => .{ .x = 0, .y = -1, .z = 0 },
        .pz => .{ .x = 0, .y = 0, .z = 1 },
        .nz => .{ .x = 0, .y = 0, .z = -1 },
    };
}

fn vecDir(vec: Vec3i) Dir {
    if (vec.x == 1) return .px;
    if (vec.x == -1) return .nx;
    if (vec.y == 1) return .py;
    if (vec.y == -1) return .ny;
    if (vec.z == 1) return .pz;
    return .nz;
}
