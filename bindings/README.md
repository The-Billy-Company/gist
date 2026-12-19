# bindings

Language packages that expose the same `SearchRequest → Match` contract as the `gist` CLI. They drive the certified engine rather than reimplementing a second matcher.

| Package | Install / Module | Role |
| --- | --- | --- |
| [`python/`](python/README.md) | `pip install gist-search` (`import gist`) | Search, `--rank`, and trigram-index lifecycle; platform wheels bundle the native `gist` binary |
| [`rust/`](rust/README.md) | `cargo add gist-search` (`use gist::…`) | Subprocess search by default, plus optional `--features native` pull-cursor FFI |
| [`go/`](go/README.md) | `github.com/The-Billy-Company/gist/bindings/go` | Nested `go.mod` (`exact` and `index` packages); pure Go by default, opt-in `-tags irgx_ffi` cgo cursor |

Each package covers search and index lifecycle only. Kinship lives in `relate`, composed verbs in `blast`, and the shared row/transport substrate in `irregex` (`irgx`).

## Transport ladder

Every binding rides the same three-tier ladder, failing open downward so accelerators never become a second source of truth:

1. **Subprocess (authoritative)** — Runs the `gist` binary with `--json`. Safe by construction: a bad pattern exits the child, never the host.
2. **UDS warm session (accelerator)** — Talks to a running `gist serve` daemon over a Unix socket and declines to subprocess on any ineligible shape or hiccup.
3. **In-process FFI (opt-in accelerator)** — Links `libgist` + `libirgx` (`cffi` in Python, `--features native` in Rust, `-tags irgx_ffi` in Go) over the pull-cursor C ABI. Bad patterns return typed errors instead of aborting the host.

## Contract authority

Request options mirror `irregex/contract/engine.toml`; transports and tool aliases live in [`../contract/surface.toml`](../contract/surface.toml); analytic rows live in `irregex/contract/analytic.toml`; kinship lives in `relate/contract/kinship.toml`. Each package runs parity tests against those contracts — land contract changes first, then update bindings.
