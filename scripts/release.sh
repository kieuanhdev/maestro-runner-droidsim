#!/usr/bin/env bash
# Build the fork's release tarballs and notes, laid out like upstream's releases.
# Usage: scripts/release.sh <tag> [out-dir]     e.g. scripts/release.sh v1.1.31-droidsim.2
# Writes into out-dir (default dist/<tag>/, gitignored):
#   maestro-runner-<version>-<os>-<arch>.tar.gz (+ .sha256) for darwin/linux, arm64/amd64,
#   each holding maestro-runner/{bin/maestro-runner,drivers/,LICENSE,README.md}, and
#   notes.md: the CHANGELOG.md section "## [<version>]".
# Builds from a clean `git archive` of the tag, so local edits never ship. The tag
# must exist and CHANGELOG.md at that tag must have the section. Bash 3 compatible.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TAG="${1:-}"
[ -n "$TAG" ] || { sed -n 2,9p "$0" >&2; exit 2; }
VERSION="${TAG#v}"
OUT="${2:-$ROOT/dist/$TAG}"
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac

git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" >/dev/null ||
  { echo "tag $TAG not found" >&2; exit 1; }
COMMIT="$(git -C "$ROOT" rev-parse --short "$TAG^{commit}")"
DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

rm -rf "$OUT"
mkdir -p "$OUT/src" "$OUT/stage"
git -C "$ROOT" archive "$TAG" | tar -x -C "$OUT/src"

# Release notes: the CHANGELOG section for this version, up to the next "## [".
awk -v h="## [$VERSION]" 'index($0, h) == 1 { f = 1; next } f && /^## \[/ { exit } f' \
  "$OUT/src/CHANGELOG.md" >"$OUT/notes.md"
grep -q '[^[:space:]]' "$OUT/notes.md" ||
  { echo "CHANGELOG.md at $TAG has no \"## [$VERSION]\" section" >&2; exit 1; }

PKG=github.com/devicelab-dev/maestro-runner/pkg/cli
LDFLAGS="-s -w -X $PKG.Version=$VERSION -X $PKG.Commit=$COMMIT -X $PKG.BuildDate=$DATE"
for platform in darwin/arm64 darwin/amd64 linux/amd64 linux/arm64; do
  os="${platform%/*}"
  arch="${platform#*/}"
  name="maestro-runner-$VERSION-$os-$arch"
  stage="$OUT/stage/$name/maestro-runner"
  mkdir -p "$stage/bin"
  (cd "$OUT/src" && CGO_ENABLED=0 GOOS="$os" GOARCH="$arch" \
    go build -trimpath -ldflags "$LDFLAGS" -o "$stage/bin/maestro-runner" .)
  cp -R "$OUT/src/drivers" "$stage/drivers"
  rm -f "$stage/drivers/embed.go"
  cp "$OUT/src/LICENSE" "$OUT/src/README.md" "$stage/"
  tar -czf "$OUT/$name.tar.gz" -C "$OUT/stage/$name" maestro-runner
  (cd "$OUT" && shasum -a 256 "$name.tar.gz" >"$name.tar.gz.sha256")
done
rm -rf "$OUT/src" "$OUT/stage"
ls -1 "$OUT"
