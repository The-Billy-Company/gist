# tools

Repository maintenance and parity scripts. Pure Python standard library, no build step — run directly with `python3 tools/<script>.py`.

| Tool | What it does |
| --- | --- |
| [`sync_contract.py`](sync_contract.py) | Verifies foreign contracts are reachable as sibling checkouts (`../irregex`, `../relate`) or via `IRGX_*_CONTRACT` |
| [`version_parity.py`](version_parity.py) | Discovers every `x-release-please-version` marker and proves it matches `build.zig.zon` and `release-please-config.json` |
| [`evidence_parity.py`](evidence_parity.py) | Discovers every `<!-- x-rgsuite-total -->` marker in Markdown and proves it matches `bench/conformance/rgsuite/results.json` |
| [`registry_readme.py`](registry_readme.py) | Checks relative links in `README.md` and `bindings/go/README.md`, and mints link-absolutized copies for PyPI and crates.io |
| [`relock.py`](relock.py) | Re-pins local path-dependency versions in `Cargo.lock` from on-disk `Cargo.toml` manifests without hitting crates.io |
| [`copyright/`](copyright/README.md) | Checks and optionally stamps Billy Company copyright headers (`--fix --year 2026`), honoring `.copyright.json` |

## Common checks

```sh
python3 tools/sync_contract.py
python3 tools/version_parity.py            # --json for machine output
python3 tools/evidence_parity.py           # --json for machine output
python3 tools/registry_readme.py --check   # omit --check to mint bindings/rust/PROJECT_README.md
python3 tools/relock.py bindings/rust --check
python3 tools/copyright/check.py
```

## Key invariants

- **Single version & evidence authority**: `build.zig.zon` owns the package version and `bench/conformance/rgsuite/results.json` owns the scoreable case count (`PASS + ORDER + FAIL`). Both `version_parity.py` and `evidence_parity.py` discover marked lines across the tree rather than keeping hand-maintained file lists, so new copies are gated the day they are added.
- **Registry README rewriting**: PyPI and crates.io resolve relative links against their own URLs rather than GitHub. `registry_readme.py` absolutizes relative targets (`raw` for images, `tree`/`blob` for paths) and rejects dead links. Python calls it from `bindings/python/hatch_readme.py` at wheel-build time; for crates.io, mint the gitignored `bindings/rust/PROJECT_README.md` right before `cargo package` so stale copies cannot ship quietly.
- **Lockfile re-pinning**: `release-please` bumps `Cargo.toml` and `irregex` versions independently, leaving `Cargo.lock` stale when `cargo publish --locked` runs. `relock.py` rewrites only local `path` package `version` fields from disk so third-party pins never move.

## Contract map

Four TOML contracts split ownership by author; parity tests fail closed when a sibling contract is unreachable:

| Contract | Author | Declares |
| --- | --- | --- |
| [`contract/surface.toml`](../contract/surface.toml) | `gist` | Transports, resident daemon wire semantics, tool aliases, published package names |
| `irregex/contract/engine.toml` | `irregex` | Request surface, match kinds, exit codes, ABI status codes, version axes |
| `irregex/contract/analytic.toml` | `irregex` | Shared row schemas, enums, and verb tables for `gist`, `relate`, and `blast` |
| `relate/contract/kinship.toml` | `relate` | Compression plane (channels, grade bands, verbs, lifecycle) |
