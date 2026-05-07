const std = @import("std");
const core = @import("core");
const types = @import("types.zig");

const cube = core.cube;
const rl = core.platform.rl;

const cubie_size = rl.Vector3{ .x = 0.96, .y = 0.96, .z = 0.96 };
const cubie_wire_size = rl.Vector3{ .x = 0.98, .y = 0.98, .z = 0.98 };
const cubie_pick_half = rl.Vector3{ .x = 0.49, .y = 0.49, .z = 0.49 };
const sticker_offset = 0.505;
const sticker_half = 0.34;

pub fn drawCube(self: anytype) void {
    for (self.session.cube.cubies) |cubie| {
        const transform = cubieTransform(self, cubie);
        rl.DrawCubeV(transform.center, cubie_size, .{ .r = 24, .g = 24, .b = 27, .a = 255 });
        rl.DrawCubeWiresV(transform.center, cubie_wire_size, .{ .r = 4, .g = 4, .b = 5, .a = 255 });

        for (cubie.stickers, 0..) |sticker, dir_index| {
            if (sticker == .none) continue;
            const dir: cube.Dir = @enumFromInt(dir_index);
            drawSticker(transform, dir, sticker);
        }
    }
}

pub fn pickCubie(self: anytype) ?types.CubiePick {
    const ray = rl.GetScreenToWorldRay(rl.GetMousePosition(), self.camera);
    var best_distance: f32 = std.math.inf(f32);
    var best: ?types.CubiePick = null;

    for (self.session.cube.cubies) |cubie| {
        const center = coordToWorld(cubie.pos);
        const box = rl.BoundingBox{
            .min = rl.Vector3Subtract(center, cubie_pick_half),
            .max = rl.Vector3Add(center, cubie_pick_half),
        };
        const hit = rl.GetRayCollisionBox(ray, box);
        if (!hit.hit or hit.distance >= best_distance) continue;

        const face = hitFace(center, hit.point);
        if (cubie.stickers[@intFromEnum(cube.faceDir(face))] == .none) continue;

        best_distance = hit.distance;
        best = .{ .face = face, .point = hit.point };
    }

    return best;
}

pub fn mouseMoveFromDrag(camera: rl.Camera3D, face: cube.Face, point: rl.Vector3, drag: rl.Vector2) cube.Move {
    const axis = cube.faceAxis(face);
    const quarter = cube.moveQuarter(.{ .face = face });
    const angle = @as(f32, @floatFromInt(quarter)) * 0.2;
    const screen_point = rl.GetWorldToScreen(point, camera);
    const screen_after = rl.GetWorldToScreen(rl.Vector3RotateByAxisAngle(point, axisVector(axis), angle), camera);
    const natural_drag = rl.Vector2Subtract(screen_after, screen_point);

    if (rl.Vector2Length(natural_drag) > 0.1) {
        return .{ .face = face, .inverse = rl.Vector2DotProduct(drag, natural_drag) < 0 };
    }

    const basis = faceBasis(cube.faceDir(face));
    const center = rl.Vector3{ .x = 0, .y = 0, .z = 0 };
    const right_screen = rl.Vector2Subtract(rl.GetWorldToScreen(rl.Vector3Add(center, basis.tangent), camera), rl.GetWorldToScreen(center, camera));
    const up_screen = rl.Vector2Subtract(rl.GetWorldToScreen(rl.Vector3Add(center, basis.bitangent), camera), rl.GetWorldToScreen(center, camera));
    const right_dot = rl.Vector2DotProduct(drag, right_screen);
    const up_dot = rl.Vector2DotProduct(drag, up_screen);
    const inverse = if (@abs(right_dot) >= @abs(up_dot)) right_dot < 0 else up_dot > 0;
    return .{ .face = face, .inverse = inverse };
}

const CubieTransform = struct {
    center: rl.Vector3,
    axis: cube.Axis = .x,
    angle: f32 = 0,
    rotating: bool = false,
};

fn cubieTransform(self: anytype, cubie: cube.Cubie) CubieTransform {
    var transform = CubieTransform{ .center = coordToWorld(cubie.pos) };

    if (self.session.active) |animation| {
        const axis = cube.faceAxis(animation.move.face);
        const layer = cube.faceLayer(animation.move.face);
        if (cube.isInLayer(cubie.pos, axis, layer)) {
            const t = rl.Clamp(animation.elapsed / animation.duration, 0, 1);
            const eased = t * t * (3 - 2 * t);
            transform.axis = axis;
            transform.angle = @as(f32, @floatFromInt(cube.moveQuarter(animation.move))) * std.math.pi / 2.0 * eased;
            transform.center = rl.Vector3RotateByAxisAngle(transform.center, axisVector(axis), transform.angle);
            transform.rotating = true;
        }
    }

    return transform;
}

fn drawSticker(transform: CubieTransform, dir: cube.Dir, sticker: cube.Sticker) void {
    const basis = faceBasis(dir);
    var normal = basis.normal;
    var tangent = basis.tangent;
    var bitangent = basis.bitangent;

    if (transform.rotating) {
        const axis = axisVector(transform.axis);
        normal = rl.Vector3RotateByAxisAngle(normal, axis, transform.angle);
        tangent = rl.Vector3RotateByAxisAngle(tangent, axis, transform.angle);
        bitangent = rl.Vector3RotateByAxisAngle(bitangent, axis, transform.angle);
    }

    const center = rl.Vector3Add(transform.center, rl.Vector3Scale(normal, sticker_offset));
    const a = rl.Vector3Add(rl.Vector3Add(center, rl.Vector3Scale(tangent, -sticker_half)), rl.Vector3Scale(bitangent, -sticker_half));
    const b = rl.Vector3Add(rl.Vector3Add(center, rl.Vector3Scale(tangent, sticker_half)), rl.Vector3Scale(bitangent, -sticker_half));
    const c = rl.Vector3Add(rl.Vector3Add(center, rl.Vector3Scale(tangent, sticker_half)), rl.Vector3Scale(bitangent, sticker_half));
    const d = rl.Vector3Add(rl.Vector3Add(center, rl.Vector3Scale(tangent, -sticker_half)), rl.Vector3Scale(bitangent, sticker_half));
    const color = stickerColor(sticker);

    rl.DrawTriangle3D(a, b, c, color);
    rl.DrawTriangle3D(a, c, d, color);
}

fn hitFace(center: rl.Vector3, point: rl.Vector3) cube.Face {
    const local = rl.Vector3Subtract(point, center);
    const ax = @abs(local.x);
    const ay = @abs(local.y);
    const az = @abs(local.z);
    if (ax >= ay and ax >= az) return if (local.x > 0) .right else .left;
    if (ay >= ax and ay >= az) return if (local.y > 0) .up else .down;
    return if (local.z > 0) .front else .back;
}

const FaceBasis = struct {
    normal: rl.Vector3,
    tangent: rl.Vector3,
    bitangent: rl.Vector3,
};

fn faceBasis(dir: cube.Dir) FaceBasis {
    return switch (dir) {
        .px => .{ .normal = .{ .x = 1, .y = 0, .z = 0 }, .tangent = .{ .x = 0, .y = 0, .z = -1 }, .bitangent = .{ .x = 0, .y = 1, .z = 0 } },
        .nx => .{ .normal = .{ .x = -1, .y = 0, .z = 0 }, .tangent = .{ .x = 0, .y = 0, .z = 1 }, .bitangent = .{ .x = 0, .y = 1, .z = 0 } },
        .py => .{ .normal = .{ .x = 0, .y = 1, .z = 0 }, .tangent = .{ .x = 1, .y = 0, .z = 0 }, .bitangent = .{ .x = 0, .y = 0, .z = -1 } },
        .ny => .{ .normal = .{ .x = 0, .y = -1, .z = 0 }, .tangent = .{ .x = 1, .y = 0, .z = 0 }, .bitangent = .{ .x = 0, .y = 0, .z = 1 } },
        .pz => .{ .normal = .{ .x = 0, .y = 0, .z = 1 }, .tangent = .{ .x = 1, .y = 0, .z = 0 }, .bitangent = .{ .x = 0, .y = 1, .z = 0 } },
        .nz => .{ .normal = .{ .x = 0, .y = 0, .z = -1 }, .tangent = .{ .x = -1, .y = 0, .z = 0 }, .bitangent = .{ .x = 0, .y = 1, .z = 0 } },
    };
}

fn coordToWorld(pos: cube.Vec3i) rl.Vector3 {
    return .{
        .x = @floatFromInt(pos.x),
        .y = @floatFromInt(pos.y),
        .z = @floatFromInt(pos.z),
    };
}

fn axisVector(axis: cube.Axis) rl.Vector3 {
    return switch (axis) {
        .x => .{ .x = 1, .y = 0, .z = 0 },
        .y => .{ .x = 0, .y = 1, .z = 0 },
        .z => .{ .x = 0, .y = 0, .z = 1 },
    };
}

fn stickerColor(sticker: cube.Sticker) rl.Color {
    return switch (sticker) {
        .none => rl.BLACK,
        .white => .{ .r = 245, .g = 245, .b = 235, .a = 255 },
        .yellow => .{ .r = 245, .g = 210, .b = 48, .a = 255 },
        .red => .{ .r = 208, .g = 43, .b = 45, .a = 255 },
        .orange => .{ .r = 239, .g = 124, .b = 35, .a = 255 },
        .blue => .{ .r = 40, .g = 101, .b = 206, .a = 255 },
        .green => .{ .r = 42, .g = 166, .b = 89, .a = 255 },
    };
}
