//! Parrot, a robot parrot that says what you type, for Dazzle: built with
//! Dazzle's modules and tools (see Dazzle's build.zig, `addApp`).
//!
//!     zig build                 the program, and its archive and catalogue (zig-out/apps)
//!     zig build test            its tests, on this computer
//!     zig build svg -- [beak]   the parrot as SVG (for its icon)
//!
//! With a Dazzle (or kete) checkout of your own beside it:
//! `zig build --fork=../dazzle`.

const std = @import("std");
const dazzle = @import("dazzle");

pub fn build(b: *std.Build) void {
    _ = dazzle.addApp(b, .{
        .name = "dazzle-parrot",
        .icon = .volume_up,
        .title = "Parrot",
        .description = "A robot parrot that says what you type",
        .about = "A robot parrot that says what you type, in your language, flapping its wings and blinking its lights as it talks.",
    });

    // The parrot as SVG: `zig build svg -- 0.5 > parrot.svg`.
    const svg = b.addExecutable(.{ .name = "svg", .root_module = b.createModule(.{
        .root_source_file = b.path("tools/svg.zig"),
        .target = b.graph.host,
        .imports = &.{.{ .name = "bird", .module = b.createModule(.{ .root_source_file = b.path("src/bird.zig"), .target = b.graph.host }) }},
    }) });
    const run_svg = b.addRunArtifact(svg);
    run_svg.addPassthruArgs();
    b.step("svg", "Write the parrot as SVG").dependOn(&run_svg.step);
}
