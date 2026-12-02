//! The robot parrot, as shapes: perched on a bar, facing out, with LED
//! eyes, a crest of metal feathers and a beak that opens as it talks.
//! It draws with any pen (see `draw`): kete's canvas in the window, SVG
//! for its icon.

const std = @import("std");

pub const Point = [2]f32;

/// Its size, in the units it is drawn in (scaled to fit where it goes).
pub const width = 200;
pub const height = 240;

/// How it is at a moment.
pub const Pose = struct {
    /// How open its beak is, 0 to 1.
    beak: f32 = 0,
    /// How open its eyes are, 0 (shut) to 1.
    eyes: f32 = 1,
    /// How far its wings are raised (radians).
    wings: f32 = 0.06,
    /// How far it is moved down (negative: up), breathing.
    bob: f32 = 0,
    /// How far its head is tilted (radians, clockwise).
    tilt: f32 = 0,
    /// How brightly its eyes and chest light up, 0 to 1.
    glow: f32 = 0,
};

/// Its colours (0xAARRGGBB).
const green = 0xff35b56a;
const green_dark = 0xff23864c;
const green_light = 0xffc9f0d6;
const belly = 0xffa8e6bd;
const blue = 0xff2f7fd6;
const blue_dark = 0xff1f5fa8;
const red = 0xffe8453c;
const yellow = 0xfff7c531;
const beak_top = 0xfff5a623;
const beak_bottom = 0xffe08b12;
const mouth = 0xff5d1f1f;
const metal = 0xff8a9aa6;
const metal_dark = 0xff56646e;
const perch = 0xff8d6e63;
const perch_dark = 0xff6d4c41;
const socket = 0xff263238;
const cheek = 0xccff8fa3;
const led_dim = 0xff1a9bc2;
const led_bright = 0xff7ff3ff;

/// Draws it with `pen`, which has
///
///     fill(points: []const Point, color: u32)          a polygon
///     circle(center: Point, radius: f32, color: u32)
///     line(points: []const Point, width: f32, color: u32)
///
/// in the units above.
pub fn draw(pen: anytype, pose: Pose) void {
    const body: Place = .{ .offset = .{ 0, pose.bob } };
    // The head turns about its neck, and moves with the body.
    const head: Place = .{ .pivot = .{ 100, 118 }, .angle = pose.tilt, .offset = .{ 0, pose.bob } };
    var buf: [ring]Point = undefined;

    // The tail, behind the perch.
    pen.fill(body.ellipse(&buf, .{ 90, 218 }, 7, 18, 0.25), blue);
    pen.fill(body.ellipse(&buf, .{ 110, 218 }, 7, 18, -0.25), blue);
    pen.fill(body.ellipse(&buf, .{ 100, 219 }, 7, 19, 0), red);

    // The perch.
    pen.fill(&.{ .{ 24, 210 }, .{ 176, 210 }, .{ 176, 222 }, .{ 24, 222 } }, perch);
    pen.circle(.{ 24, 216 }, 6, perch);
    pen.circle(.{ 176, 216 }, 6, perch);
    pen.line(&.{ .{ 24, 219 }, .{ 176, 219 } }, 2, perch_dark);

    // The body: green, with a pale front, a grille lit as it talks, and
    // bolts.
    pen.fill(body.ellipse(&buf, .{ 100, 158 }, 46, 54, 0), green);
    pen.fill(body.ellipse(&buf, .{ 100, 170 }, 28, 38, 0), belly);
    const grille = mix(green_dark, led_bright, pose.glow);
    for ([_]f32{ 160, 168, 176 }) |y| pen.line(&.{ body.at(.{ 88, y }), body.at(.{ 112, y }) }, 3, grille);
    for ([_]Point{ .{ 63, 150 }, .{ 137, 150 }, .{ 70, 188 }, .{ 130, 188 } }) |p| pen.circle(body.at(p), 2.5, metal);

    // The feet, gripping the perch (they stay on it).
    for ([_]f32{ 86, 114 }) |x| {
        pen.fill(&.{ .{ x - 3, 198 }, .{ x + 3, 198 }, .{ x + 3, 211 }, .{ x - 3, 211 } }, metal);
        for ([_]f32{ -7, 0, 7 }) |dx| pen.fill(ellipseAt(&buf, .{ x + dx, 212 }, 3.5, 5, dx * 0.06), metal_dark);
    }

    // The wings, from the shoulders, raised as it talks.
    wing(pen, .{ 58, 126 }, pose.wings, 1);
    wing(pen, .{ 142, 126 }, -pose.wings, -1);

    // The crest: three metal feathers.
    for ([_]f32{ -0.5, 0, 0.5 }, [_]u32{ red, yellow, red }) |a, color| {
        const base: Point = .{ 100, 46 };
        const c = add(base, rotate(.{ 0, -16 }, a));
        pen.fill(head.ellipse(&buf, c, 7, 20, a), color);
    }

    // The head, with its face plate and rosy cheeks.
    pen.fill(head.ellipse(&buf, .{ 100, 80 }, 42, 42, 0), green);
    pen.fill(head.ellipse(&buf, .{ 100, 86 }, 34, 30, 0), green_light);
    // Bolts for ears.
    for ([_]Point{ .{ 58, 80 }, .{ 142, 80 } }) |e| {
        pen.circle(head.at(e), 6, metal);
        pen.circle(head.at(e), 2.5, metal_dark);
    }
    pen.circle(head.at(.{ 72, 98 }), 6, cheek);
    pen.circle(head.at(.{ 128, 98 }), 6, cheek);

    // The eyes: LEDs in their sockets, which blink, and glow brighter as
    // it talks.
    const led = mix(led_dim, led_bright, 0.35 + 0.65 * pose.glow);
    for ([_]Point{ .{ 83, 74 }, .{ 117, 74 } }) |e| {
        pen.circle(head.at(e), 13, socket);
        pen.fill(head.ellipse(&buf, e, 9, @max(9 * pose.eyes, 1), 0), led);
        if (pose.eyes > 0.5) pen.circle(head.at(.{ e[0] - 3, e[1] - 3 }), 2.5, 0xffffffff);
    }

    // The beak: the lower half drops open, showing the mouth.
    const open = 16 * std.math.clamp(pose.beak, 0, 1);
    pen.fill(head.points(&buf, &.{ .{ 89, 95 }, .{ 111, 95 }, .{ 107, 104 + open }, .{ 93, 104 + open } }), mouth);
    pen.fill(head.points(&buf, &.{
        .{ 91, 99 + open },   .{ 109, 99 + open }, .{ 106, 106 + open },
        .{ 100, 110 + open }, .{ 94, 106 + open },
    }), beak_bottom);
    pen.fill(head.points(&buf, &.{
        .{ 85, 89 },   .{ 115, 89 }, .{ 113, 97 }, .{ 106, 104 },
        .{ 100, 109 }, .{ 94, 104 }, .{ 87, 97 },
    }), beak_top);
    pen.circle(head.at(.{ 100, 94 }), 2, beak_bottom);
}

/// A wing hanging from `shoulder`, turned out by `angle`; `side` is 1 on
/// its right (the left of the picture), -1 on its left.
fn wing(pen: anytype, shoulder: Point, angle: f32, side: f32) void {
    const w: Place = .{ .pivot = shoulder, .angle = angle };
    var buf: [ring]Point = undefined;
    const x = shoulder[0];
    const y = shoulder[1];
    pen.fill(w.ellipse(&buf, .{ x - 6 * side, y + 34 }, 15, 40, 0.12 * side), blue);
    // Its feathers' tips, and the lines between them.
    pen.fill(w.ellipse(&buf, .{ x - 10 * side, y + 62 }, 8, 14, 0.2 * side), red);
    for ([_]f32{ 0, 7 }) |d| pen.line(&.{ w.at(.{ x - (2 + d) * side, y + 30 }), w.at(.{ x - (5 + d) * side, y + 56 }) }, 2, blue_dark);
}

/// The points in an ellipse's outline.
const ring = 36;

/// Where shapes go: turned by `angle` about `pivot`, then moved by
/// `offset`.
const Place = struct {
    pivot: Point = .{ 0, 0 },
    angle: f32 = 0,
    offset: Point = .{ 0, 0 },

    fn at(pl: Place, p: Point) Point {
        return add(add(rotate(sub(p, pl.pivot), pl.angle), pl.pivot), pl.offset);
    }

    fn points(pl: Place, out: []Point, ps: []const Point) []const Point {
        for (out[0..ps.len], ps) |*o, p| o.* = pl.at(p);
        return out[0..ps.len];
    }

    fn ellipse(pl: Place, out: *[ring]Point, center: Point, rx: f32, ry: f32, angle: f32) []const Point {
        _ = ellipseAt(out, center, rx, ry, angle);
        for (out) |*p| p.* = pl.at(p.*);
        return out;
    }
};

/// An ellipse centred on `center`, turned by `angle`.
fn ellipseAt(out: *[ring]Point, center: Point, rx: f32, ry: f32, angle: f32) []const Point {
    for (out, 0..) |*p, i| {
        const t = std.math.tau * @as(f32, @floatFromInt(i)) / ring;
        p.* = add(center, rotate(.{ rx * @cos(t), ry * @sin(t) }, angle));
    }
    return out;
}

fn add(a: Point, b: Point) Point {
    return .{ a[0] + b[0], a[1] + b[1] };
}

fn sub(a: Point, b: Point) Point {
    return .{ a[0] - b[0], a[1] - b[1] };
}

/// `p` turned clockwise (on the screen) by `angle` about the origin.
fn rotate(p: Point, angle: f32) Point {
    const c = @cos(angle);
    const s = @sin(angle);
    return .{ c * p[0] - s * p[1], s * p[0] + c * p[1] };
}

/// From colour `a` (at 0) to `b` (at 1).
fn mix(a: u32, b: u32, t_: f32) u32 {
    const t = std.math.clamp(t_, 0, 1);
    var out: u32 = 0;
    inline for (0..4) |k| {
        const shift = 8 * k;
        const ca: f32 = @floatFromInt((a >> shift) & 0xff);
        const cb: f32 = @floatFromInt((b >> shift) & 0xff);
        out |= @as(u32, @intFromFloat(@round(ca + (cb - ca) * t))) << shift;
    }
    return out;
}

/// How it moves by itself, at `t` seconds, talking as loud as `level`
/// (0 to 1): breathing, blinking, its wings and head moving as it talks.
pub fn poseAt(t: f32, level: f32) Pose {
    // A blink every few seconds.
    const since_blink = @mod(t, 3.7);
    const blink = if (since_blink < 0.16) @abs(since_blink / 0.08 - 1) else 1;
    return .{
        .beak = level,
        .eyes = blink,
        .wings = 0.06 + 0.04 * @sin(t * 1.3) + level * 0.35 * (0.5 + 0.5 * @sin(t * 16)),
        .bob = 1.5 * @sin(t * 2.1),
        .tilt = 0.05 * @sin(t * 0.7) + level * 0.08 * @sin(t * 9),
        .glow = level,
    };
}

test "colours mix" {
    try std.testing.expectEqual(@as(u32, 0xff000000), mix(0xff000000, 0xffffffff, 0));
    try std.testing.expectEqual(@as(u32, 0xffffffff), mix(0xff000000, 0xffffffff, 1));
    try std.testing.expectEqual(@as(u32, 0xff808080), mix(0xff000000, 0xffffffff, 0.5));
}

test "it draws within its bounds" {
    const Bounds = struct {
        lo: Point = .{ std.math.inf(f32), std.math.inf(f32) },
        hi: Point = .{ -std.math.inf(f32), -std.math.inf(f32) },
        fn take(b: *@This(), p: Point, r: f32) void {
            b.lo = .{ @min(b.lo[0], p[0] - r), @min(b.lo[1], p[1] - r) };
            b.hi = .{ @max(b.hi[0], p[0] + r), @max(b.hi[1], p[1] + r) };
        }
        pub fn fill(b: *@This(), ps: []const Point, _: u32) void {
            for (ps) |p| b.take(p, 0);
        }
        pub fn circle(b: *@This(), c: Point, r: f32, _: u32) void {
            b.take(c, r);
        }
        pub fn line(b: *@This(), ps: []const Point, w: f32, _: u32) void {
            for (ps) |p| b.take(p, w / 2);
        }
    };
    for ([_]f32{ 0, 0.5, 1 }) |level| {
        var t: f32 = 0;
        while (t < 8) : (t += 0.05) {
            var b: Bounds = .{};
            draw(&b, poseAt(t, level));
            try std.testing.expect(b.lo[0] >= 0 and b.lo[1] >= 0 and b.hi[0] <= width and b.hi[1] <= height);
        }
    }
}
