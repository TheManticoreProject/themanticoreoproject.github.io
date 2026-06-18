# Manticore API docs generation

The `/docs/manticore/` section of the site is **auto-generated** from the latest
release of the [Manticore](https://github.com/TheManticoreProject/Manticore) Go
library. Do not hand-edit anything under `content/docs/manticore/` — changes are
overwritten on the next sync.

## How it works

`gen-manticore-docs.sh` drives the whole pipeline:

1. Resolves the target release tag (argument, or the latest release via `gh`).
2. Shallow-clones Manticore at that tag.
3. Runs [`gomarkdoc`](https://github.com/princjef/gomarkdoc) once per package,
   using the custom templates in [`gomarkdoc-templates/`](./gomarkdoc-templates).
4. Prepends Hugo front matter and writes one `_index.md` per package, mirroring
   the import-path tree, plus section stubs for intermediate directories.
5. Records the generated version in `data/manticore.yaml` (used for the on-page
   version banner and for change detection in CI).

## The custom templates

The templates exist so gomarkdoc's Markdown renders under Hugo with
`markup.goldmark.renderer.unsafe = false`:

- `file.gotxt` — strips the "DO NOT EDIT" banner and gomarkdoc footer; front
  matter is added by the script instead (keeps YAML escaping out of Go templates).
- `func.gotxt` / `type.gotxt` — emit symbol headings as real Markdown headings
  carrying an explicit goldmark id attribute (`{#anchor}`) instead of raw
  `<a name="...">` HTML, so in-page anchor links survive.
- `value.gotxt` — drops the per-value raw HTML anchor.
- `example.gotxt` — renders examples as a heading + code block instead of a
  `<details>` accordion (which Hugo would drop as raw HTML).

## Running locally

```sh
# latest release
scripts/gen-manticore-docs.sh

# a specific tag
scripts/gen-manticore-docs.sh v1.1.5

# then build
hugo --gc --minify
```

Requirements: Go (>= the version in Manticore's `go.mod`), `git`, and `gh`
(authenticated). `gomarkdoc` is installed automatically if missing.

Docs are generated with `GOOS=windows` by default, since Manticore is a
Windows/Active-Directory–focused library; override with `MANTICORE_GOOS`.

## Automation

The generated tree under `content/docs/manticore/` (and `data/manticore.yaml`)
is **git-ignored** — it is produced fresh at build time, not committed. The
Pages deploy workflow (`.github/workflows/deploy.yml`) runs this script before
`hugo`, so every deploy ships docs for the current latest release. A daily
`schedule` trigger on that workflow redeploys to pick up new Manticore releases.
