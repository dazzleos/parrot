//! The parrot as SVG, for its icon (src/icon.png) and for looking at:
//!
//!     svg [beak] [eyes] > parrot.svg      (beak and eyes open 0 to 1)
//!
//! `zig build svg -- 0.8 > parrot.svg`.

const std = @import("std");
const bird = @import("bird");

const Pen = struct {
    out: *std.Io.Writer,

    fn color(pen: *Pen, c: u32) void {
        pen.out.print("fill=\"#{x:0>6}\" fill-opacity=\"{d:.3}\"", .{ c & 0xffffff, @as(f32, @floatFromInt(c >> 24)) / 255 }) catch {};
    }

    pub fn fill(pen: *Pen, ps: []const bird.Point, c: u32) void {
        pen.out.writeAll("<polygon points=\"") catch {};
        for (ps) |p| pen.out.print("{d:.2},{d:.2} ", .{ p[0], p[1] }) catch {};
        pen.out.writeAll("\" ") catch {};
        pen.color(c);
        pen.out.writeAll("/>\n") catch {};
    }

    pub fn circle(pen: *Pen, c: bird.Point, r: f32, col: u32) void {
        pen.out.print("<circle cx=\"{d:.2}\" cy=\"{d:.2}\" r=\"{d:.2}\" ", .{ c[0], c[1], r }) catch {};
        pen.color(col);
        pen.out.writeAll("/>\n") catch {};
    }

    pub fn line(pen: *Pen, ps: []const bird.Point, w: f32, c: u32) void {
        pen.out.writeAll("<polyline points=\"") catch {};
        for (ps) |p| pen.out.print("{d:.2},{d:.2} ", .{ p[0], p[1] }) catch {};
        pen.out.print("\" fill=\"none\" stroke-linecap=\"round\" stroke-width=\"{d:.2}\" stroke=\"#{x:0>6}\"/>\n", .{ w, c & 0xffffff }) catch {};
    }
};

pub fn main(init: std.process.Init) !void {
    var args = init.minimal.args.iterate();
    _ = args.next();
    var pose: bird.Pose = .{};
    if (args.next()) |a| pose.beak = try std.fmt.parseFloat(f32, a);
    if (args.next()) |a| pose.eyes = try std.fmt.parseFloat(f32, a);
    pose.glow = pose.beak;
    var buf: [4096]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 {d} {d}\" width=\"{d}\" height=\"{d}\">\n", .{ bird.width, bird.height, bird.width, bird.height });
    var pen: Pen = .{ .out = out };
    bird.draw(&pen, pose);
    try out.writeAll("</svg>\n");
    try out.flush();
}
