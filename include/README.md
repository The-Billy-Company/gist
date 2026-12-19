# include

Public C ABI header for `libgist` — one flat, versioned file: [`gist.h`](gist.h).

Implementation lives in [`../src/surface/ffi/`](../src/surface/ffi/), and [`../src/root.zig`](../src/root.zig) exports the `gist_*` symbols. [`gist.h`](gist.h) `#include`s `<irgx.h>` for shared status codes, pattern-semantics flags, engine/cancel handles, and the `irgx_rows_*` row cursor; consumers link both `libgist` and `libirgx`.

## API surface

- **Introspection** — `gist_abi_version` (session ABI axis) and `gist_trigram_count`. Engine version, PCRE2 version, and schema digest come from `libirgx`.
- **Callback warm session (push)** — `gist_open`, `gist_search`, and `gist_close` over an opaque `gist_session`, streaming `gist_match` records to a callback.
- **Pull cursor** — `gist_search_cursor`, `gist_cursor_next`, `gist_cursor_next_batch`, `gist_cursor_matched`, and `gist_cursor_close` over a shared `irgx_engine` and optional `irgx_cancel`.
- **Rank producer** — `gist_run` with `GIST_OP_RANK`, returning an `irgx_rows *` walked by `irgx_rows_*` from `libirgx`. Kinship and sweep live in `relate.h`; compose lives in `blast.h`.

Index building stays a Zig/CLI surface — the C ABI searches the live tree and never mints a persisted index.

## Invariants

- **Status codes, never abort**: Unknown flags or struct sizes fail closed with `IRGX_INVALID`; declined or stale tiers return `IRGX_STALE` so the host falls back to the cold subprocess.
- **Borrowed memory lifetimes**: Callback pointers are valid only during the callback (do not re-enter the session). Pull-cursor `path` and `line` alias the cursor arena until `gist_cursor_close`, while `submatches` alias scratch until the next cursor step.
- **Rootless walk**: `nroots == 0` walks the current working directory identically to cold `gist`.
- **Independent version axes**: Bump `gist_abi_version` only on breaking session changes (additive symbols keep it stable). The engine plane versions via `irgx_abi_version` and analytic rows via `irgx_schema_digest`.

Contract pin: `[meta].abi_version` in `irregex/contract/engine.toml` (`IRGX_ENGINE_CONTRACT` overrides). Consumed by [`../bindings/`](../bindings/README.md).
