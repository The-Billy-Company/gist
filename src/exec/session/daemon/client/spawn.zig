// Copyright (c) 2026 The Billy Company
//! gist resident client — best-effort daemon auto-spawn.
//!
//! The warm path only pays off if a daemon is actually running, but an agent's
//! reflex is a bare `gist <pattern> -l` with zero setup — nobody runs `gist
//! serve` by hand. So when an *eligible* query finds no daemon listening, the
//! cold CLI fires one off detached and then answers this query cold as usual:
//! the current call pays the cold walk, every subsequent eligible query within
//! the daemon's warm window is served from RAM (~in-memory latency, no per-query
//! tree walk — the kqueue/inotify watcher even elides the reconcile).
//!
//! It is a pure accelerator, exactly like the watcher: any failure (fork/exec
//! error, unsupported target, a peer that won the race) is swallowed and the
//! query still runs cold. Correctness never depends on the spawn succeeding.
//!
//! Herd-safety is the daemon's job, not ours: ~10 coworker CLIs can each fork a
//! `gist serve` at once, but `serve.run`'s advisory `flock` admits exactly one —
//! the losers exit immediately without touching the socket (see `serve.zig`).
//! We only avoid the obviously-wasteful spawn when a daemon is already up.

const std = @import("std");
const request = @import("irregex").session.request;
const run = @import("irregex").engine.search;
const session_spawn = @import("../../conduit/spawn.zig");
const rendezvous = @import("../../conduit/rendezvous.zig");
const standdown = @import("../../warden/standdown.zig");
const ration = @import("../../warden/ration.zig");
const fault = @import("irregex").fault;
const home = @import("irregex").index.home;
const net = std.Io.net;

/// Fire off a detached `gist serve` iff this query would benefit from a warm
/// daemon and none is listening yet. Never blocks on the daemon (it warms in the
/// background); never errors (the caller runs cold regardless).
pub fn maybeSpawn(
    gpa: std.mem.Allocator,
    io: std.Io,
    env: *const std.process.Environ.Map,
    argv: []const []const u8,
    socket_path: []const u8,
) void {
    if (comptime !session_spawn.can_spawn) return;
    // Opt-outs: an explicit disable, a parity-gate context (which must exercise
    // the raw engine, not a served answer), or a caller managing its own daemon.
    for ([_][]const u8{ "GIST_NO_AUTOSERVE", "GIST_NO_PARALLEL", "GIST_SESSION_SOCK" }) |k|
        if (env.get(k) != null) return;
    // A tree with no edge is one a daemon must not be started for. The mirror
    // is the whole corpus held in RAM and the rendezvous is a socket in the
    // artifact home, so a rootless daemon spawned from a home directory would
    // read the person's entire machine into memory and park its socket among
    // their own files — for a query that is already answering, cold, correctly.
    // `home.hosted` is the same boundary `index` refuses to build across.
    if (!home.hosted()) return;
    // Only the shapes the daemon can actually accelerate are worth warming for.
    // A scoped query is eligible too — the rootless daemon spawned here serves
    // any subtree of the CWD tree — so warming for it is worthwhile; `sa` is a
    // throwaway (the mode and root count suffice for the tty/stdin gate below).
    var sa: request.ScopeArgs = .{};
    const req = request.classify(argv, &sa) catch return;
    // The client declines these shapes up front (`client.attempt`), so a daemon
    // would never serve them: `-c` stays cold (per-file layout), a TTY stdout
    // gets cold's interactive presentation, and a readable stdin is a stream
    // search. Don't burn a resident corpus warming for a shape that can't land.
    if (req.mode == .count or (std.Io.File.stdout().isTty(io) catch false) or
        (req.filter.roots.len == 0 and run.readableStdin())) return;
    // A daemon may have come up since the client's dial (a coworker's spawn, or
    // one still binding). Probe once; if it answers, leave it be.
    if (rendezvous.address(socket_path)) |ua| {
        if (ua.connect(io) catch null) |stream| {
            stream.close(io);
            return;
        }
    } else |_| return;
    // A daemon that could not fit this tree in its memory ration left a note
    // (`warden/standdown.zig`). Honor it: without this the ceiling would just
    // convert an unbounded daemon into a spawn storm — every query forking a
    // process that loads part of a mirror, meets the ceiling, and dies. Passing
    // our own ration is what lets a raised `GIST_MEMORY_MB` take effect at once
    // instead of waiting out the note's expiry.
    if (standdown.standing(io, socket_path, ration.ration())) return;
    // No root arg: bare `gist serve` serves the rootless CWD walk the child
    // inherits — exactly the tree this rootless query walks cold (warm==cold
    // parity), and the CWD-relative socket keeps scopes from a differently-rooted
    // daemon apart.
    fault.spare("detach serve for the next query", session_spawn.detach(gpa, io, "serve"));
}
