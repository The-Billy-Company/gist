# shell

Generated manual page (`gist(1)`) and shell completions for zsh, bash, fish, and PowerShell. Nothing here is hand-written: `gist --generate` mints every artifact straight from the live flag catalog rendered by [`src/surface/cli/primer/`](../src/surface/cli/primer/README.md), so a flag can never exist in the parser and go missing from a completion menu.

| File | Purpose |
| --- | --- |
| [`install.sh`](install.sh) | Mints all 5 artifacts under `zig-out/share/` and symlinks them into each installed shell's lookup path |
| [`check.sh`](check.sh) | Verifies syntax, `mandoc -Tlint`, `SOURCE_DATE_EPOCH` reproducibility, zero-fork completions, zsh grouping, and verb rules |

## Install

`zig build` runs [`install.sh`](install.sh) automatically unless you opt out:

```sh
zig build                    # build gist and install man + completions
GIST_SHELL_INSTALL=0 zig build
gist --generate man          # or mint a single artifact directly
```

| Target | Installed path | Extra wiring |
| --- | --- | --- |
| `man` | `$XDG_DATA_HOME/man/man1/gist.1` | None if `$XDG_DATA_HOME/man` is on `manpath` |
| `complete-zsh` | First writable `*/site-functions` on `$fpath` (fallback `$XDG_DATA_HOME/zsh/site-functions`) | Clears `~/.zcompdump*` so `compinit` picks it up |
| `complete-bash` | `$XDG_DATA_HOME/bash-completion/completions/gist` | None (`bash-completion` 2.x autoloads it) |
| `complete-fish` | `$XDG_CONFIG_HOME/fish/completions/gist.fish` | None |
| `complete-powershell` | `$XDG_DATA_HOME/gist/gist.ps1` | Dot-source it from `$PROFILE` |

Because every destination is a symlink into `zig-out/share/`, a rebuild refreshes all shells at once. Uninstalled shells are skipped, existing real files are never overwritten, and re-running is a no-op. On Windows, [`../install.ps1`](../install.ps1) handles the PowerShell completion (adding a guarded dot-source to `$PROFILE`) and man page, falling back from symlink to copy when unprivileged.

## Why generate instead of hand-write

- **Zero forks at tab time**: File types (with globs) and encodings are baked into static arrays at generation time rather than spawning `gist` on every `<TAB>`.
- **Grouped menus & derived exclusions**: `gist -<TAB>` and `gist(1)` group flags by what they change (corpus, semantics, presentation, execution, configuration), and mutually exclusive flags (`-i`/`-s`/`-S`) derive directly from the parser.
- **Proven by [`check.sh`](check.sh)**: Each installed shell parses its own file, `mandoc` lints `gist(1)`, every zsh flag lands in exactly one caption with value tags ahead of option groups, verbs complete only at `argv[1]`, bash splits glued short flags (`-tzig`), and any tab-time subprocess fails the suite.
