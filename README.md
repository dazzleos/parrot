# Parrot

A cartoon parrot that says what you type, flapping its wings as it
talks. An app for [Dazzle](https://github.com/dazzleos/dazzle).

Install it on Dazzle from Settings, Software.

## Building

Parrot is built with Dazzle's modules and tools, through Dazzle's `addApp`
(see its `build.zig`): a commit of Dazzle's, as `build.zig.zon` pins it.
Zig is the version Dazzle's `scripts/zig` fetches:

    git clone https://github.com/dazzleos/dazzle ../dazzle
    ../dazzle/scripts/zig build test    # the tests, on this computer
    ../dazzle/scripts/zig build         # the program, and zig-out/apps

With changes of your own to Dazzle, build with that checkout instead:
`--fork=../dazzle`.

Parrot speaks with Dazzle's speech service, which runs Reo. The parrot is
drawn from shapes in `src/bird.zig`; `zig build svg -- 0.5 > parrot.svg`
draws it as SVG (its beak half open), which is how `src/icon.png` was
made.

To try it on Linux, run Dazzle's speech service (built with `zig build
speech` in Dazzle; it speaks English there) and point Parrot at it:

    dazzle-speech $XDG_RUNTIME_DIR/speech &
    PARROT_SPEECH=$XDG_RUNTIME_DIR/speech zig build run -Dplatform=linux
