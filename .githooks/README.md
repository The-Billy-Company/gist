# Git hooks

Checked-in Git hooks for this repository.

| Hook | What it does |
| --- | --- |
| [`pre-push`](pre-push) | Lints committed Markdown changes with `markdownlint-cli2` before refs leave your machine |

## Enable

Point your clone at this folder once:

```sh
git config core.hooksPath .githooks
```

## How `pre-push` works

- **Committed bytes, not the working tree**: Exports added or modified `*.md` files (plus `.markdownlint-cli2.jsonc`) from each pushed commit via `git archive` into a temporary directory, so unstaged edits never skew the result.
- **Zero local setup beyond `npx`**: Runs `npx --yes markdownlint-cli2@0.23.1 --no-globs` against only the changed Markdown files and exits cleanly when a push touches no Markdown.
