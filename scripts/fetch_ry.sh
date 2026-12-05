#!/usr/bin/env bash
set -euo pipefail

# Download a prebuilt ry binary for the exact pinned consumer ref.
# Exit codes:
#   0  prebuilt binary downloaded, SHA256-verified, and installed to <dest>
#   2  no exact prebuilt release for <pinned-ref> (caller falls back to source build)
#   1  hard error (invalid args, SHA256 verification failure, or broken binary)

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <pinned-ref> <dest-binary>" >&2
  exit 1
fi

ref="$1"
dest="$2"
repo="${RY_REPO:-sims1253/ry}"

case "$(uname -s):$(uname -m)" in
  Linux:x86_64) target="x86_64-unknown-linux-gnu" ;;
  Linux:aarch64|Linux:arm64) target="aarch64-unknown-linux-gnu" ;;
  *)
    echo "No prebuilt ry target configured for $(uname -s)/$(uname -m)." >&2
    exit 2
    ;;
esac

resolve_exact_tag() {
  local pinned="$1"
  local tag
  if tag="$(gh release view "$pinned" --repo "$repo" --json tagName --jq '.tagName' 2>/dev/null)" && [ -n "$tag" ]; then
    printf '%s\n' "$tag"
    return 0
  fi
  tag="$(gh api "repos/${repo}/tags?per_page=100" 2>/dev/null | jq -r --arg sha "$pinned" '[.[] | select(.commit.sha == $sha)][0].name // empty' || true)"
  if [ -n "$tag" ] && gh release view "$tag" --repo "$repo" --json tagName >/dev/null 2>&1; then
    printf '%s\n' "$tag"
    return 0
  fi
  return 1
}

if ! tag="$(resolve_exact_tag "$ref")"; then
  echo "No prebuilt ry release in ${repo} matches pinned ref ${ref}; fallback to source build." >&2
  exit 2
fi

archive="ry-cli-${target}.tar.gz"
checksum="${archive}.sha256"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if ! gh release download "$tag" --repo "$repo" -p "$archive" -p "$checksum" -D "$tmp"; then
  echo "Release ${tag} in ${repo} does not provide ${archive} and ${checksum}; fallback to source build." >&2
  exit 2
fi

if [ ! -f "$tmp/$archive" ] || [ ! -f "$tmp/$checksum" ]; then
  echo "Missing downloaded asset or checksum for ${tag}; fallback to source build." >&2
  exit 2
fi

expected_sha="$(awk '{print $1; exit}' "$tmp/$checksum")" || exit 1
if ! [[ "$expected_sha" =~ ^[0-9a-fA-F]{64}$ ]]; then
  echo "Invalid SHA256 checksum file for ${archive} (${tag})." >&2
  exit 1
fi

echo "Verifying ${archive} (${tag})..." >&2
printf '%s  %s\n' "$expected_sha" "$tmp/$archive" | sha256sum -c - || exit 1

tar -xzf "$tmp/$archive" -C "$tmp" "ry-cli-${target}/ry" || exit 1
mkdir -p "$(dirname "$dest")" || exit 1
cp "$tmp/ry-cli-${target}/ry" "$dest" || exit 1
chmod +x "$dest" || exit 1

"$dest" --version || exit 1
echo "Installed prebuilt ry (${tag}, ${target}) to ${dest}." >&2
