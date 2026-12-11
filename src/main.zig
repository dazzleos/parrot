//! Parrot: a cartoon parrot that says what you type.
//!
//!     dazzle-parrot
//!
//! It speaks with the speech service (see Dazzle's sys.speech), in the
//! system's language, and moves its beak as it talks. It runs until its
//! window is closed.

const std = @import("std");
const sys = @import("sys");
const kete = @import("kete");
const kete_vc4 = @import("kete_vc4");
const locale = @import("locale");
const platform = @import("platform").platform;
const bird = @import("bird.zig");
const Voice = @import("voice.zig").Voice;

const print = sys.print;

pub const min_size = [2]u32{ 320, 360 };
pub const open_size = [2]u32{ 520, 640 };

pub fn main(init: std.process.Init) u8 {
    if (platform == .dazzle) sys.logToKmsgIfStderr();
    run(init) catch |err| {
        print(sys.log_error ++ "dazzle-parrot: error: {s}\n", .{@errorName(err)});
        return 1;
    };
    return 0;
}

/// What the window asked for, and what is typed.
const Actions = struct {
    text: kete.TextDocument,
    say: bool = false,

    fn requestSay(a: *Actions) void {
        a.say = true;
    }
};

/// The window's root: the parrot, and a field to type in.
const Root = struct {
    voice: *const Voice,
    actions: *Actions,

    pub fn build(r: *const Root, cx: *kete.BuildContext) kete.Widget {
        const field = cx.make(kete.Padding{ .padding = .{ .left = 16, .right = 16, .top = 8, .bottom = 16 }, .child = cx.make(kete.Row{
            .spacing = 8,
            .cross_axis_alignment = .center,
            .children = &.{
                cx.make(kete.Expanded{ .child = cx.make(kete.TextField{
                    .doc = &r.actions.text,
                    .placeholder = "Type something for Parrot to say",
                    .width = std.math.inf(f32),
                    .max_len = kete.TextField.capacity,
                    .autofocus = true,
                    .on_submit = .of(r.actions, Actions.requestSay),
                }) }),
                cx.make(kete.IconButton{
                    .icon = .volume_up,
                    .variant = .filled,
                    .on_press = .of(r.actions, Actions.requestSay),
                }),
            },
        }) });
        return cx.make(kete.Column{
            .cross_axis_alignment = .stretch,
            .children = if (r.voice.mute) &.{
                cx.make(kete.Expanded{ .child = cx.make(Parrot{ .voice = r.voice }) }),
                cx.make(kete.Padding{ .padding = .symmetric(16, 0), .child = cx.make(kete.Text{
                    .text = "Parrot has lost its voice: speech is not working.",
                    .text_align = .center,
                }) }),
                field,
            } else &.{
                cx.make(kete.Expanded{ .child = cx.make(Parrot{ .voice = r.voice }) }),
                field,
            },
        });
    }
};

/// The parrot, moving all the time, and talking as loudly as its voice.
const Parrot = struct {
    voice: *const Voice,

    pub const State = struct {
        /// How open its beak is: it opens with the voice, and closes a
        /// little more slowly.
        beak: f32 = 0,
    };

    pub fn layout(_: *const Parrot, _: *kete.WidgetNode, c: kete.Constraints) kete.Size {
        return c.constrain(.{ .w = c.max_w, .h = c.max_h });
    }

    pub fn minSize(_: *const Parrot, _: *kete.WidgetNode, c: kete.Constraints) kete.Size {
        return c.constrain(.{ .w = bird.width / 2, .h = bird.height / 2 });
    }

    pub fn paint(self: *const Parrot, n: *kete.WidgetNode, p: *kete.Painter) void {
        const state = n.state(State);
        const level = self.voice.level;
        state.beak = if (level > state.beak) level else state.beak + (level - state.beak) * 0.3;
        n.ui.needs_frame = true;

        const t: f32 = @floatCast(@as(f64, @floatFromInt(n.ui.now_ns % (1000 * std.time.ns_per_s))) / std.time.ns_per_s);
        var pose = bird.poseAt(t, state.beak);
        pose.beak = state.beak;

        // As big as fits, in the middle, on a spotlight.
        const w = n.size.w;
        const h = n.size.h;
        const margin = 16;
        const scale = @max(@min((w - 2 * margin) / bird.width, (h - 2 * margin) / bird.height), 0.1);
        const origin: kete.Point = .{ (w - bird.width * scale) / 2, (h - bird.height * scale) / 2 };
        const c = p.canvas();
        c.fillCircle(.{ w / 2, h / 2 }, 0.45 * @min(w, h), n.ui.theme.primary_container.withAlpha(0.35));
        var pen: Pen = .{ .canvas = c, .origin = origin, .scale = scale };
        bird.draw(&pen, pose);
    }
};

/// Draws the parrot's shapes on kete's canvas.
const Pen = struct {
    canvas: *kete.gfx.Canvas,
    origin: kete.Point,
    scale: f32,

    fn at(pen: *const Pen, p: bird.Point) kete.Point {
        return .{ pen.origin[0] + p[0] * pen.scale, pen.origin[1] + p[1] * pen.scale };
    }

    fn placed(pen: *const Pen, buf: []kete.Point, ps: []const bird.Point) []const kete.Point {
        const n = @min(ps.len, buf.len);
        for (buf[0..n], ps[0..n]) |*o, p| o.* = pen.at(p);
        return buf[0..n];
    }

    pub fn fill(pen: *Pen, ps: []const bird.Point, color: u32) void {
        var buf: [64]kete.Point = undefined;
        pen.canvas.fillPolygon(pen.placed(&buf, ps), .argb(color));
    }

    pub fn circle(pen: *Pen, center: bird.Point, radius: f32, color: u32) void {
        pen.canvas.fillCircle(pen.at(center), radius * pen.scale, .argb(color));
    }

    pub fn line(pen: *Pen, ps: []const bird.Point, width: f32, color: u32) void {
        var buf: [64]kete.Point = undefined;
        const placed_ = pen.placed(&buf, ps);
        pen.canvas.strokePolyline(placed_, false, width * pen.scale, .argb(color));
        // Round ends.
        for ([_]kete.Point{ placed_[0], placed_[placed_.len - 1] }) |e| pen.canvas.fillCircle(e, width * pen.scale / 2, .argb(color));
    }
};

fn run(init: std.process.Init) !void {
    const gpa = std.heap.page_allocator;
    var voice: Voice = .{ .gpa = gpa };
    defer voice.deinit();
    // On Linux (for trying it out), the service's socket can be given:
    // `dazzle-speech /tmp/speech` and PARROT_SPEECH=/tmp/speech.
    if (init.environ_map.get("PARROT_SPEECH")) |path| voice.socket_path = path;
    voice.voice = sys.speech.voiceFor(locale.load().language.code());

    var actions: Actions = .{ .text = .{ .gpa = gpa } };
    defer actions.text.deinit();
    const root: Root = .{ .voice = &voice, .actions = &actions };
    const window: kete.App.WindowOptions = .{
        .title = "Parrot",
        .root = .of(&root),
        .size = open_size,
        .min_size = min_size,
        .on_close_request = .close,
    };

    if (platform == .linux) {
        const app = try kete.App.init(gpa, init.io, init.minimal.environ, .{ .on_last_window_closed = .quit });
        defer app.deinit();
        _ = try app.openWindow(window);
        while (try app.step(std.time.ns_per_s / 60)) {
            if (update(&voice, &actions)) for (app.windows.items) |w| {
                w.dirty = true;
            };
        }
        return;
    }

    var host: kete_vc4.Host = undefined;
    try host.init(gpa, init.io, init.minimal.environ, .{ .app_id = "dazzle-parrot" });
    defer host.deinit();
    _ = try host.app.openWindow(window);
    var woken: ?std.os.linux.fd_t = null;
    var wait_ns: u64 = std.time.ns_per_s;
    while (try host.step(wait_ns)) {
        if (update(&voice, &actions)) host.redraw();
        // The service's answers wake the loop.
        if (voice.fd() != woken) {
            if (woken) |fd| host.wakeOn(fd, false);
            if (voice.fd()) |fd| host.wakeOn(fd, true);
            woken = voice.fd();
        }
        wait_ns = voice.step(sys.nowNs()) orelse std.time.ns_per_s;
    }
}

/// Does what the window asked, and hears the voice. Returns whether
/// anything changed.
fn update(voice: *Voice, actions: *Actions) bool {
    var changed = voice.service();
    if (actions.say) {
        actions.say = false;
        const text = std.mem.trim(u8, actions.text.text(), " \t");
        if (text.len > 0) {
            const was_mute = voice.mute;
            voice.say(text);
            // It starts again, empty, for the next thing to say.
            actions.text.setText("");
            changed = true;
            if (voice.mute != was_mute) changed = true;
        }
    }
    if (platform == .linux) _ = voice.step(sys.nowNs());
    return changed;
}

test {
    _ = bird;
    _ = @import("voice.zig");
}
