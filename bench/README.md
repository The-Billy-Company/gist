# bench

Everything that measures or judges the compiled **`gist` binary**. Kernel microbenchmarks live in the sibling `irregex/bench/` repository because they time code this repo does not own; if a lane needs a built `gist` executable, it lives here.

Folders are organized by what they prove rather than by internal mechanism:

| Folder | What it proves |
| --- | --- |
| [`conformance/`](conformance/README.md) | Fail-closed correctness with zero timing claims: `gates/` (parity, contract, oracle), `rgsuite/` (`rg` drop-in replay), `diag/` (stderr goldens), `shapes/` (CLI-shape matrix), and `targets/` (cross-compile matrix) |
| [`dominance/`](dominance/README.md) | Measured product performance: `races/` (competitor head-to-heads), `session/` (warm daemon tier), `evaluate/` (lifecycle, footprint, scaling, concurrency), and `partition/` (`--docs`/`--code`/`--data`) |
| [`certificate/`](certificate/README.md) | Published Dominance-and-Fit claim: `mint/` runners, `report/` writers and `stats.py`, `guard/` checks, `ledger/` history, and frozen `artifact/` receipts |
| `rungs/` | Per-mechanism product proofs — currently [`warden/`](rungs/warden/bench.zig), which bounds the resident memory ceiling's per-allocation overhead against `smp_allocator` (3.0 ns/op 8-thread, 4.5 ns/op serial) |
| [`apparatus/`](apparatus/README.md) | Shared test machinery, not a claim: the `gist-bench` `harness/`, race `corpora/`, and the sibling binary resolver (`roots.sh`) |

## Measured lanes

```sh
zig build lab                                   # build gist-bench + warden → zig-out/bin
zig build -Doptimize=ReleaseFast bench          # corpus build cost + query slate
zig build -Doptimize=ReleaseFast verify         # match sets for the rg equality oracle
zig build -Doptimize=ReleaseFast session        # warm persistent-client → daemon path
zig build certify                               # Layer A (add sudo for hardware cycles)
zig build flagbench                             # per-flag cost (-i / -n / -v)
zig build sessionprof                           # warm-session seam breakdown
zig build warden                                # resident memory ceiling overhead budget
```

## Correctness parity slate

Each gate resolves and builds its own binaries via [`apparatus/roots.sh`](apparatus/roots.sh), so no prior `zig build` is required:

```sh
cd bench/conformance/gates/parity
bash line_parity.sh          # line-output shape matches rg across engines
bash unicode_parity.sh       # case folding, classes, boundaries, (?-u)
bash index_elision_parity.sh # persisted index changes speed, never results
bash phantom_walk_parity.sh  # snapshot changes syscalls, never results
bash partition_parity.sh     # --docs/--code/--data are total and disjoint
bash type_union_parity.sh    # every -t flag reaches the answer
```

`patterns_corpus_parity.sh` also builds sibling `relate` to cross-check `relate patterns` against `gist -l`. It requires an explicit corpus input; generate an offline tree with `bench/apparatus/corpora/fetch.sh torture`:

```sh
GIST_CORPUS_ROOT="$PWD/.local/gist-corpora/torture" GIST_PARITY_SLATE=torture \
  bench/conformance/gates/parity/patterns_corpus_parity.sh
```

## Split with `irregex/bench/`

`irregex/bench/` owns kernel-only `rungs/`, architectural `bounds/` (port, memory roofline, candidate-byte floor), and the three shared Zig modules (`irregex/bench/apparatus/harness/`: 12-class probe registry, PMU counters, bootstrap/Mann-Whitney math). `gist-bench` imports those modules through the `irregex` dependency so product races and engine rungs share identical class names and statistics while keeping the dependency arrow one-way (`gist` → `irregex`).
