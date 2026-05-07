const std = @import("std");
const builtin = @import("builtin");
const raylib = @import("raylib");

const emsdk_version = "4.0.9";

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const single_threaded = if (target.result.os.tag == .emscripten) true else null;

    const raylib_dep = b.dependency("raylib", .{
        .target = target,
        .optimize = optimize,
    });

    const entt_dep = b.dependency("entt", .{
        .target = target,
        .optimize = optimize,
    });

    const raylib_artifact = raylib_dep.artifact("raylib");
    const raylib_path = raylib_dep.path("src");
    const entt_mod = entt_dep.module("zig-ecs");

    if (target.result.os.tag == .emscripten) {
        raylib_artifact.root_module.single_threaded = true;
        entt_mod.single_threaded = true;
    }

    const wasm_panic_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .root_source_file = b.path("src/wasm_panic.zig"),
        .single_threaded = single_threaded,
    });

    const core_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .root_source_file = b.path("src/core/core.zig"),
        .single_threaded = single_threaded,
        .imports = &.{
            .{ .name = "entt", .module = entt_mod },
            .{ .name = "wasm_panic", .module = wasm_panic_mod },
        },
    });

    core_mod.linkLibrary(raylib_artifact);
    core_mod.addIncludePath(raylib_path);

    const app_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .root_source_file = b.path("src/app/app.zig"),
        .single_threaded = single_threaded,
        .imports = &.{
            .{ .name = "core", .module = core_mod },
            .{ .name = "wasm_panic", .module = wasm_panic_mod },
        },
    });

    const exe_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .root_source_file = b.path("src/main.zig"),
        .single_threaded = single_threaded,
        .imports = &.{
            .{ .name = "app", .module = app_mod },
            .{ .name = "wasm_panic", .module = wasm_panic_mod },
        },
        .link_libc = true,
    });

    if (target.result.os.tag == .emscripten) {
        const emsdk_dep = b.dependency("emsdk", .{});
        const emsdk_sysroot = emsdk_dep.path("upstream/emscripten/cache/sysroot/include");

        raylib_artifact.root_module.addIncludePath(emsdk_sysroot);
        core_mod.addIncludePath(emsdk_sysroot);
        app_mod.addIncludePath(emsdk_sysroot);
        exe_mod.addIncludePath(emsdk_sysroot);

        const wasm = b.addLibrary(.{
            .name = "rubikz",
            .root_module = exe_mod,
        });

        const emcc_flags = raylib.emsdk.emccDefaultFlags(b.allocator, .{
            .optimize = optimize,
            .asyncify = true,
        });

        var emcc_settings = raylib.emsdk.emccDefaultSettings(b.allocator, .{
            .optimize = optimize,
        });

        try emcc_settings.put("INITIAL_MEMORY", "134217728");
        try emcc_settings.put("USE_GLFW", "3");
        try emcc_settings.put("EXPORTED_FUNCTIONS", "[_main]");

        const emsdk_step = activateEmsdkStep(b, raylib_artifact);
        wasm.step.dependOn(emsdk_step);

        const emcc_step = emccInstallStep(b, wasm, .{
            .flags = emcc_flags,
            .settings = emcc_settings,
            .shell_file_path = b.path("index.html"),
            .install_dir = .{ .custom = "web" },
        });
        emcc_step.dependOn(emsdk_step);

        b.getInstallStep().dependOn(emcc_step);
        return;
    }

    const exe = b.addExecutable(.{
        .name = "Rubikz",
        .root_module = exe_mod,
    });

    b.installArtifact(exe);

    const run_step = b.step("run", "Run Rubikz executable");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    const core_tests = b.addTest(.{
        .root_module = core_mod,
    });
    const app_tests = b.addTest(.{
        .root_module = app_mod,
    });

    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&b.addRunArtifact(core_tests).step);
    test_step.dependOn(&b.addRunArtifact(app_tests).step);
}

fn emsdkScriptPath(b: *std.Build) []const u8 {
    return std.fs.path.join(b.allocator, &.{
        b.dependency("emsdk", .{}).path("").getPath(b),
        switch (builtin.target.os.tag) {
            .windows => "emsdk.bat",
            else => "emsdk",
        },
    }) catch unreachable;
}

fn emccPath(b: *std.Build) []const u8 {
    return std.fs.path.join(b.allocator, &.{
        b.dependency("emsdk", .{}).path("").getPath(b),
        "upstream",
        "emscripten",
        switch (builtin.target.os.tag) {
            .windows => "emcc.bat",
            else => "emcc",
        },
    }) catch unreachable;
}

fn activateEmsdkStep(b: *std.Build, raylib_artifact: *std.Build.Step.Compile) *std.Build.Step {
    const emsdk_script_path = emsdkScriptPath(b);

    const emsdk_install = b.addSystemCommand(&.{ emsdk_script_path, "install", emsdk_version });
    emsdk_install.step.dependOn(&raylib_artifact.step);

    switch (builtin.target.os.tag) {
        .linux, .macos => {
            emsdk_install.step.dependOn(&b.addSystemCommand(&.{ "chmod", "+x", emsdk_script_path }).step);
        },
        else => {},
    }

    const emsdk_activate = b.addSystemCommand(&.{ emsdk_script_path, "activate", emsdk_version });
    emsdk_activate.step.dependOn(&emsdk_install.step);

    const chmod_emcc = b.addSystemCommand(&.{ "chmod", "+x", emccPath(b) });
    chmod_emcc.step.dependOn(&emsdk_activate.step);

    return &chmod_emcc.step;
}

const EmccInstallOptions = struct {
    flags: std.StringHashMap(void),
    settings: std.StringHashMap([]const u8),
    shell_file_path: ?std.Build.LazyPath = null,
    install_dir: std.Build.InstallDir,
};

fn emccInstallStep(
    b: *std.Build,
    wasm: *std.Build.Step.Compile,
    options: EmccInstallOptions,
) *std.Build.Step {
    const emcc = b.addSystemCommand(&.{emccPath(b)});

    var flags = options.flags.iterator();
    while (flags.next()) |kvp| {
        emcc.addArg(kvp.key_ptr.*);
    }

    var settings = options.settings.iterator();
    while (settings.next()) |kvp| {
        emcc.addArg(std.fmt.allocPrint(
            b.allocator,
            "-s{s}={s}",
            .{ kvp.key_ptr.*, kvp.value_ptr.* },
        ) catch unreachable);
    }

    emcc.addArtifactArg(wasm);
    for (wasm.root_module.getGraph().modules) |module| {
        for (module.link_objects.items) |link_object| {
            switch (link_object) {
                .other_step => |compile_step| {
                    if (compile_step.kind == .lib) {
                        emcc.addArtifactArg(compile_step);
                    }
                },
                else => {},
            }
        }
    }

    emcc.addArg("-o");
    const out_file = emcc.addOutputFileArg(b.fmt("{s}.html", .{wasm.name}));

    if (options.shell_file_path) |shell_file_path| {
        emcc.addArg("--shell-file");
        emcc.addFileArg(shell_file_path);
        emcc.addFileInput(shell_file_path);
    }

    const install_step = b.addInstallDirectory(.{
        .source_dir = out_file.dirname(),
        .install_dir = options.install_dir,
        .install_subdir = "",
    });
    install_step.step.dependOn(&emcc.step);

    return &install_step.step;
}
