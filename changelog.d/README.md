# changelog.d

Towncrier news fragments for `gist`. Fragments fold into [`../CHANGELOG.md`](../CHANGELOG.md) on release and become the GitHub Release body verbatim — do not hand-edit `CHANGELOG.md` mid-PR.

## Workflow

```sh
towncrier create +<slug>.<type>.md
# write the fragment body, then on release:
towncrier build --version x.y.z
```

Write a fragment in the same PR as any user-visible, API, behavior, performance, or security change. Skip only for comment-only, formatting-only, or internal refactors with zero observable delta.

## Fragment types

Filenames follow `+<slug>.<type>.md`, where `<type>` is one of:

| Type | Use |
| --- | --- |
| `note` | Optional release lede rendered above every category (at most once per release) |
| `added` | New features or flags |
| `changed` | Behavior or contract changes |
| `deprecated` | Features scheduled for removal |
| `removed` | Removed features or flags |
| `fixed` | Bug fixes |
| `security` | Security fixes or hardening |

[`../towncrier.toml`](../towncrier.toml) sets `ignore = [".gitkeep", "README.md"]`, so any typoed filename fails the release build loudly instead of being silently dropped.

## Authoring rules

- **Layout is preserved**: `wrap = false` keeps multiple paragraphs, dash bullets, and fenced code blocks intact when folded into `CHANGELOG.md`.
- **No relative links**: Fragments fold into `CHANGELOG.md` at the repository root, so paths like `../tools/x.py` break on release. Name repo paths in backticks or use absolute URLs.
