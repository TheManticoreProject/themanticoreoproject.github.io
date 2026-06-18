#!/usr/bin/env bash
#
# gen-manticore-docs.sh
#
# Generates Hugo content for the /docs/manticore/ section from the latest
# release of the Manticore Go library, using gomarkdoc with the custom
# templates in scripts/gomarkdoc-templates/.
#
# The custom templates emit goldmark-safe Markdown (explicit {#anchor} heading
# ids instead of raw <a name> HTML), so the docs render with Hugo's
# markup.goldmark.renderer.unsafe = false. This script owns the Hugo-specific
# scaffolding: per-package front matter and the section _index.md tree.
#
# Usage:
#   scripts/gen-manticore-docs.sh [version-tag]
#
# If no tag is given, the latest published release is resolved with `gh`.
#
# Env overrides:
#   MANTICORE_GOOS   GOOS used for go list / gomarkdoc (default: windows,
#                    since Manticore is a Windows/AD-focused library).
#   GOMARKDOC_VERSION  gomarkdoc module version to install (default: v1.1.0).
set -euo pipefail

REPO="TheManticoreProject/Manticore"
MODULE="github.com/${REPO}"
GOMARKDOC_VERSION="${GOMARKDOC_VERSION:-v1.1.0}"
MANTICORE_GOOS="${MANTICORE_GOOS:-windows}"

# Resolve paths relative to the repository root (parent of scripts/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SITE_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TPL_DIR="${SCRIPT_DIR}/gomarkdoc-templates"
DOCS_ROOT="${SITE_ROOT}/content/docs/manticore"
DATA_FILE="${SITE_ROOT}/data/manticore.yaml"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }

# --- Resolve the release tag -------------------------------------------------
TAG="${1:-}"
if [ -z "${TAG}" ]; then
  log "Resolving latest ${REPO} release tag via gh"
  TAG="$(gh release view --repo "${REPO}" --json tagName --jq .tagName)"
fi
log "Target version: ${TAG}"

# --- Tooling -----------------------------------------------------------------
GOBIN="${GOBIN:-$(go env GOPATH)/bin}"
export GOBIN
if ! command -v gomarkdoc >/dev/null 2>&1 && [ ! -x "${GOBIN}/gomarkdoc" ]; then
  log "Installing gomarkdoc ${GOMARKDOC_VERSION}"
  go install "github.com/princjef/gomarkdoc/cmd/gomarkdoc@${GOMARKDOC_VERSION}"
fi
GOMARKDOC="$(command -v gomarkdoc || echo "${GOBIN}/gomarkdoc")"

# --- Clone Manticore at the tag ----------------------------------------------
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
log "Cloning ${REPO}@${TAG}"
git clone --depth 1 --branch "${TAG}" "https://github.com/${REPO}.git" "${WORK}/src" >/dev/null 2>&1

# --- Enumerate packages ------------------------------------------------------
log "Enumerating packages (GOOS=${MANTICORE_GOOS})"
mapfile -t PKGS < <(cd "${WORK}/src" && GOOS="${MANTICORE_GOOS}" go list ./... 2>/dev/null | sort)
log "Found ${#PKGS[@]} packages"

# --- Reset output tree -------------------------------------------------------
rm -rf "${DOCS_ROOT}"
mkdir -p "${DOCS_ROOT}"

GENERATED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Escape a string for use inside a YAML single-quoted scalar: collapse newlines
# and double any single quotes. Backslashes are literal in single-quoted YAML,
# which matters because Go synopses contain Windows paths like \srvsvc.
yaml_escape() { printf '%s' "${1//\'/\'\'}" | tr '\n\r' '  '; }

emit_frontmatter() {
  # $1 title  $2 importpath  $3 description  $4 is_package(true/false)
  local title imp desc is_pkg
  title="$(yaml_escape "$1")"; imp="$(yaml_escape "$2")"
  desc="$(yaml_escape "$3")"; is_pkg="$4"
  printf -- '---\n'
  printf -- "title: '%s'\n" "${title}"
  printf -- "linkTitle: '%s'\n" "${title}"
  if [ -n "${desc}" ]; then
    printf -- "description: '%s'\n" "${desc}"
  else
    printf -- "description: 'Go API reference for the %s package of the Manticore security library.'\n" "${title}"
  fi
  printf -- "importPath: '%s'\n" "${imp}"
  printf -- 'isPackage: %s\n' "${is_pkg}"
  printf -- "manticoreVersion: '%s'\n" "${TAG}"
  printf -- '---\n\n'
}

# --- Generate one Markdown file per package ----------------------------------
for pkg in "${PKGS[@]}"; do
  rel="${pkg#"${MODULE}"}"; rel="${rel#/}"
  if [ -z "${rel}" ]; then
    target_dir="${DOCS_ROOT}"        # module root package
  else
    target_dir="${DOCS_ROOT}/${rel}"
  fi
  mkdir -p "${target_dir}"

  name="${pkg##*/}"
  synopsis="$(cd "${WORK}/src" && GOOS="${MANTICORE_GOOS}" go list -f '{{.Doc}}' "${pkg}" 2>/dev/null || true)"

  body="$(cd "${WORK}/src" && GOOS="${MANTICORE_GOOS}" "${GOMARKDOC}" \
    --template-file "file=${TPL_DIR}/file.gotxt" \
    --template-file "func=${TPL_DIR}/func.gotxt" \
    --template-file "type=${TPL_DIR}/type.gotxt" \
    --template-file "value=${TPL_DIR}/value.gotxt" \
    --template-file "example=${TPL_DIR}/example.gotxt" \
    --repository.url "https://github.com/${REPO}" \
    --repository.default-branch "${TAG}" \
    "${pkg}" 2>/dev/null || true)"

  {
    emit_frontmatter "${name}" "${pkg}" "${synopsis}" "true"
    printf '%s\n' "${body}"
  } > "${target_dir}/_index.md"
done

# --- Fill in structural section stubs (path components without a package) ----
while IFS= read -r d; do
  [ -f "${d}/_index.md" ] && continue
  name="${d##*/}"
  rel="${d#"${DOCS_ROOT}/"}"
  emit_frontmatter "${name}" "${MODULE}/${rel}" \
    "Packages under ${name} in the Manticore security library." "false" \
    > "${d}/_index.md"
done < <(find "${DOCS_ROOT}" -mindepth 1 -type d | sort)

# --- Top-level section landing page ------------------------------------------
{
  cat <<EOF
---
title: "Manticore"
linkTitle: "Manticore"
description: "Auto-generated Go API reference for the Manticore security library, the offensive and defensive primitives behind The Manticore Project tools."
isPackage: false
isDocsRoot: true
importPath: "${MODULE}"
manticoreVersion: "${TAG}"
generatedAt: "${GENERATED_AT}"
---

The reference below is generated automatically from the
[\`${MODULE}\`](https://github.com/${REPO}) source at release **${TAG}** using
[gomarkdoc](https://github.com/princjef/gomarkdoc). Browse the package tree to
read the documented types, functions, and constants for each package.
EOF
} > "${DOCS_ROOT}/_index.md"

# --- Record the generated version (banner + change detection) ----------------
mkdir -p "$(dirname "${DATA_FILE}")"
{
  printf '# Generated by scripts/gen-manticore-docs.sh - do not edit by hand.\n'
  printf 'docs_version: "%s"\n' "${TAG}"
  printf 'docs_generated_at: "%s"\n' "${GENERATED_AT}"
  printf 'package_count: %s\n' "${#PKGS[@]}"
} > "${DATA_FILE}"

log "Done. Generated docs for ${#PKGS[@]} packages at ${TAG}."
