const core = @import("core");

const cube = core.cube;
const rl = core.platform.rl;

pub const CubiePick = struct {
    face: cube.Face,
    point: rl.Vector3,
};

pub const Gesture = struct {
    pick: CubiePick,
    start_mouse: rl.Vector2,
};
