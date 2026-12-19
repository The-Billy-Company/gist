# gist

`gist` is indexed regex search for a live working tree. It is designed around two goals:

- **The tree always tells the truth**: A persisted index and a resident daemon can skip work, but they can never invent a file set or return stale bytes. Every candidate is verified against the files on disk right now, and any uncertainty falls open to a live scan.
- **Keep the `rg` reflex, cut the agent tax**: `gist` keeps ripgrep's command shape, `.gitignore` rules, Unicode defaults, stdout framing, and `0`/`1`/`2` exit codes, then adds a trigram + crest candidate index, a fail-open resident session, and definition-first `--rank` results for the repeated search loop coding agents run.

We built `gist` because coding agents do not run one giant search — they ask dozens of small exact questions while editing the tree underneath. Powered by [`irregex`](https://github.com/The-Billy-Company/irregex) (which owns the regex engines, trigram/crest indexes, corpus walk, and ranking math), this repository is the product chassis: the `gist` CLI, the resident daemon, the C ABI, language bindings, editor/shell integrations, and the conformance and benchmark gates.

| Folder | Contents |
| --- | --- |
| [`src/`](src/) | The `gist` CLI face, `--generate` primer, resident UDS daemon, memory `warden`, and `libgist` C ABI |
| [`include/`](include/) | Public C header ([`gist.h`](include/gist.h)) for the in-process search session, pull cursor, and `--rank` producer |
| [`contract/`](contract/) | Authoritative surface contract ([`surface.toml`](contract/surface.toml)) for transports, daemon wire semantics, and tool aliases |
| [`bindings/`](bindings/README.md) | Python (`cffi`), Rust, and Go (`cgo`) packages driving the same engine and transport ladder |
| [`editor/`](editor/vim/README.md) & [`shell/`](shell/README.md) | Vim/Neovim plugin (`:grep`-as-gist, streamed quickfix) and generated man page + bash/zsh/fish/PowerShell completions |
| [`bench/`](bench/README.md) | Ripgrep differential conformance (`rgsuite`), permanent correctness-before-performance gates, and the statistical dominance certificate |
| [`research/`](research/gist/CLAIM.md) | Product thesis ([`CLAIM.md`](research/gist/CLAIM.md)), landscape review ([`PRIOR_ART.md`](research/gist/PRIOR_ART.md)), and evidence inventory ([`TESTING.md`](research/gist/TESTING.md)) |

## Overview

One matcher sits behind three execution paths, and all three must return the same answer:

```text
argv / request
  │
  ├── Resident UDS daemon (gist serve)  ── warm corpus + trigram index + kqueue/inotify barrier
  ├── In-process C ABI (libgist)        ── callback stream or pull cursor for Python / Rust / Go
  └── Cold subprocess (authoritative)   ── always capable of answering every supported request
        │
        ▼
  live walk ─▶ trigram + crest read-elision ─▶ verify current bytes (SIMD / DFA / Pike / PCRE2) ─▶ emit / rank
```

The walk owns inclusion (`.gitignore`, `.ignore`, `.rgignore`, hidden files, globs, and types). The persisted index owns only read-elision: required trigrams and a crest sidecar prove most files cannot match, changed files are automatically reconciled from disk, and every survivor is checked against current bytes. `--no-index` forces a pure live walk and acts as the built-in oracle for the indexed path.

When a request is eligible, the CLI transparently dials the per-repository `gist serve` daemon over a Unix socket (auto-spawning it after a cold miss unless `GIST_NO_AUTOSERVE=1`). Any unsupported flag shape, TTY output, readable stdin, watcher doubt, or 2-second deadline miss declines cleanly to the cold subprocess.

## Highlights

### Drop-in `rg` contract & deliberate improvements

- **Measured parity**: Tested directly against a live `rg` 15.2.0 oracle across **411<!-- x-rgsuite-total -->/411** scoreable mined upstream cases (both parallel and serial walk engines, 0 in-scope failures), **186/186** documented flags, multiline/PCRE2/flag/transform suites, and a shrink-only differential fuzzer over hostile corpora. `gist --schema` prints the machine-readable flag contract generated from the live parse table.
- **Docs, code, and data (`--docs`, `--code`, `--data`)**: Partitions every file into one of three disjoint genera (prose, implementation, config) with exact `--no-*` complements, daemon-eligible and extensible via `--type-add` or `.irregex.toml`.
- **Indexed PCRE2 (`-P` / `--engine auto`)**: Runs vendored PCRE2 10.47 with JIT and resource caps behind the same trigram prefilter as the linear RE2/Pike engine, so lookaround and backreferences still skip provable non-candidates.
- **Strictly better edges**: Searches NUL-bearing `--binary` files in full; decompresses gzip, zlib, zstd, and xz in-process for `-z`; parallelizes `--sort` / `--sortr`; emits OSC-8 `--hyperlink` without forcing color; batches `--line-buffered` writes and ramps `--block-buffered` output for instant `| head -1`; and accepts both ripgrep's and Python `re`'s by-value escapes (`\u`, `\U`, `\N{NAME}`, octal) plus `(?x)` verbose mode inside comments and character classes.

### Two indexes, one truth

- **Candidate filter (trigrams + crest sidecar)**: Small, mmap-backed, and never authoritative. Required trigrams prune normal regexes and literals; the crest sidecar prunes literal-free class repetitions (like `[0-9a-f]{12}`) that trigram indexes otherwise concede to a full scan. When stale files outnumber elided ones, `gist` kicks off a detached re-anchor automatically (`GIST_NO_REANCHOR` disables it).
- **Codex shelf (`gist codex`)**: A separate compressed FM-index self-index for exact literal `count` and `tally` queries in `O(|pattern|)` time without opening source files, reporting any files modified since the shelf was built.
- **Bounded footprint**: `gist index` and `gist serve` refuse a home directory or filesystem root, and corpus-sized tiers stay inside `GIST_DISK_MB` (default 512 MiB).

### Ranked search, ergonomics & embeddings

- **Definition-first ranking (`--rank[=N]`)**: Scores every verified match with weighted Reciprocal Rank Fusion over declaration geometry, lexical density, path depth, and authored-vs-generated signals, returning the top `N` (default 20) without dropping anything from the unranked search surface.
- **Agent-friendly defaults**: Keeps a soft ~25k-token / 100 KiB output budget (`--uncap` or `GIST_UNCAP=1` lifts it), sends evidence-backed hints to stderr (`GIST_HINTS=0` mutes them), and reads personal terminal preferences from `$XDG_CONFIG_HOME/gist/preferences` only on an interactive TTY — never in pipes, scripts, or the daemon.
- **Zero-fork completions & editor plugin**: `gist --generate` mints `gist(1)` and bash/zsh/fish/PowerShell completions straight from the flag catalog (all file types and encodings baked in), and [`editor/vim/`](editor/vim/README.md) streams `--vimgrep` results into Vim/Neovim quickfix.
- **In-process C ABI & bindings**: [`include/gist.h`](include/gist.h) exposes both callback-streaming (`gist_open`/`gist_search`/`gist_close`) and cancellable pull-cursor (`gist_search_cursor`/`gist_cursor_next`/`gist_run`) APIs over `libgist` + `libirgx`, consumed by [`bindings/python`](bindings/python/README.md), [`bindings/rust`](bindings/rust/README.md), and [`bindings/go`](bindings/go/README.md).

## Getting Started

### Install

```sh
pip install gist-search      # installs the native `gist` binary on PATH (plus `import gist`)
```

Prebuilt release archives (`macOS`, `Linux`, and `Windows` × `x86_64` / `arm64`) with `SHA256SUMS` are attached to each GitHub release. Language packages drive the same binary and ABI (distributed as `gist-search` on PyPI and crates.io because `gist` was taken):

| Language | Install | Import |
| --- | --- | --- |
| Python | `pip install gist-search` | `import gist` |
| Rust | `cargo add gist-search` | `use gist::…` |
| Go | `go get github.com/The-Billy-Company/gist/bindings/go` | `import ".../bindings/go/exact"` |

### Quickstart

No index or setup is required — type `gist` where you would type `rg`:

```sh
gist 'SearchRequest'                  # live search from current directory (auto-accelerated if indexed)
gist 'SearchRequest' src -n           # scoped search with line numbers
gist 'SearchRequest' --rank           # top 20 definitions and uses
gist 'SessionStore' --docs            # search only prose (--no-docs for code/data)
gist 'foo(?=bar)' -P                  # indexed PCRE2 (or --engine auto)
gist 'begin.*end' -U                  # native multiline search
gist 'needle' --no-index              # force pure live walk (differential oracle)
```

Index, daemon, codex, and introspection commands:

```sh
gist index                            # build/refresh the persisted trigram + crest index
gist status --json                    # inspect index freshness, size, and daemon state
gist serve [ROOT...]                  # run the resident Unix-socket daemon explicitly
gist codex build && gist codex count 'literal'
gist --schema                         # machine-readable flag and compatibility manifest
gist --generate man                   # also complete-{bash,zsh,fish,powershell}
```

## Build & Test

Requires Zig 0.16.0+ and a sibling `../irregex` checkout (release builds pin URL + hash in [`build.zig.zon`](build.zig.zon)).

```sh
zig build                             # ReleaseFast `gist` binary + libgist/libirgx → zig-out/
zig build test                        # ReleaseSafe sharded unit suite (via brigade)
zig build check                       # compile-only check
zig build coverage                    # per-function coverage via kcov
```

To run a single test without Zig's run-step cache masking environment changes, filter and invoke the compiled test binary directly with `BRIGADE_TIMES=1`:

```sh
zig build test -Dtest-filter='<name>' -Dtest-shards=1
```

To reproduce the ripgrep differential oracle and permanent correctness-before-performance gate order (see [`bench/conformance/rgsuite/`](bench/conformance/rgsuite/README.md) and [`bench/certificate/artifact/`](bench/certificate/artifact/README.md) for the recorded 2.10×–7.76× cold speedups over `rg` across all 12 query classes):

```sh
python3 bench/conformance/rgsuite/run.py
./bench/conformance/gates/contract/ci_order.sh
```

![gist fail-closed statistical certificate forest plot](assets/gist-certify-forest.png)

## Freshness & Trust Model

- **Live-tree authority**: Indexes, snapshots, and resident memory only elide work. Every candidate is verified against current bytes, and any watcher overflow, generation skew, or unsupported flag declines to the authoritative cold scan.
- **Metered resident memory**: The daemon routes every heap allocation through [`warden`](src/exec/session/warden/warden.zig), a hard per-session byte ceiling that reclaims cached answers first and declines to cold on OOM rather than letting a background daemon bloat.
- **Hostile-corpus posture**: Untrusted files and patterns are treated as adversarial inputs; PCRE2 runs with resource caps and unknown flags fail closed with exit `2`. Report vulnerabilities privately per [`SECURITY.md`](SECURITY.md).

## Ideas & Prior Art

`gist` is a systems composition over decades of regex, indexing, and search research (the crest sieve for literal-free class repetitions lives in `irregex`). We owe the most to:

- **Unindexed grep peers & oracle**: BurntSushi's [`ripgrep`](https://github.com/BurntSushi/ripgrep) (our CLI grammar, ignore dialect, exit codes, and live `rgsuite` differential oracle), alongside `ugrep`, `ag`, GNU `grep`, and `git grep` as unindexed PCRE-capable scan peers.
- **Indexed code search**: Russ Cox's [trigram-index design](https://swtch.com/~rsc/regexp/regexp4.html) and `google/codesearch` (`cindex`/`csearch`), Sourcegraph's [Zoekt](https://github.com/sourcegraph/zoekt), GitHub's [Blackbird](https://github.blog/engineering/architecture-optimization/the-technology-behind-githubs-new-code-search/), Microsoft's [`tgrep`](https://github.com/microsoft/tgrep) (the closest local-agent client/server shape), `livegrep`, Hound, `qgrep`, and the n-gram indexing literature (Cho & Rajagopalan 2002, Kim et al. 2010, PostgreSQL `pg_trgm`, RE2 `FilteredRE2`, Gibney & Thankachan 2021, Zhang et al. 2025).
- **Matching engines & scanning**: Ken Thompson's NFA simulation (CACM 1968), the Pike VM, Russ Cox's `re1`, Google [RE2](https://github.com/google/re2), `rust-regex`'s UTF-8 range decomposition, BurntSushi's `memchr` SIMD presence gates, and vendored [PCRE2](https://www.pcre.org/current/doc/html/) 10.47 with JIT.
- **Ranking, taxonomy & self-indexing**: Cormack, Clarke & Büttcher's [Reciprocal Rank Fusion](https://doi.org/10.1145/1571941.1572114) (SIGIR 2009) for `--rank`, GitHub Linguist's documentation taxonomy for `--docs`/`--code`/`--data`, and the FM-index self-index (`irregex` shelf) behind `gist codex`.
- **Outside the claim**: `gist` is an exact/regex byte locator — not semantic code intelligence (LSP, SCIP, Universal Ctags), not structural AST search/rewriting (Semgrep, ast-grep, Comby, OpenRewrite), and not hosted multi-repository search. Compression kinship (`relate`) and blast-radius composition (`blast`) live in separate packages.

See [`research/gist/CLAIM.md`](research/gist/CLAIM.md), [`research/gist/PRIOR_ART.md`](research/gist/PRIOR_ART.md), [`research/gist/TESTING.md`](research/gist/TESTING.md), and [`NOTICE`](NOTICE) for full citations, boundaries, and provenance.

## License

Licensed under [Apache-2.0](LICENSE). No third-party source is bundled in this repository; see [`NOTICE`](NOTICE), [`CONTRIBUTING.md`](CONTRIBUTING.md), and [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).
