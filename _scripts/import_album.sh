#!/usr/bin/env bash
# Import photos from a shared Google Photos album into the site gallery.
#
# Usage: _scripts/import_album.sh <slug> <shared-album-url>
#   e.g. _scripts/import_album.sh englewood-first-friday-2025 https://photos.app.goo.gl/abc123
#
# Downloads every photo to assets/gallery/<slug>/full (1600px) and
# assets/gallery/<slug>/thumbs (600px). Then add an entry for <slug> to
# _data/gallery.yml. Re-running skips photos that already exist.
#
# Google Photos has no official API for shared albums; this reads the
# public album page. If Google changes that page, download the photos
# manually and drop them into the full/ folder, then run with --thumbs-only.

set -euo pipefail

slug="${1:?usage: import_album.sh <slug> <album-url> | <slug> --thumbs-only}"
src="${2:?usage: import_album.sh <slug> <album-url> | <slug> --thumbs-only}"

root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$root/assets/gallery/$slug"
mkdir -p "$dir/full" "$dir/thumbs"

if [[ "$src" != "--thumbs-only" ]]; then
  page="$(curl -sL -A 'Mozilla/5.0' "$src")"
  # Photo base URLs appear in the page as ["https://lh3.googleusercontent.com/pw/...",width,height
  urls="$(printf '%s' "$page" \
    | grep -oE '\["https://lh3\.googleusercontent\.com/pw/[A-Za-z0-9_-]+",[0-9]+,[0-9]+' \
    | sed -E 's/^\["([^"]+)".*/\1/' | awk '!seen[$0]++')"

  count="$(printf '%s\n' "$urls" | grep -c . || true)"
  if [[ "$count" -eq 0 ]]; then
    echo "No photos found. Is the album shared publicly via link?" >&2
    exit 1
  fi
  echo "Found $count photos"

  i=0
  while IFS= read -r url; do
    i=$((i + 1))
    out="$dir/full/$(printf '%03d' "$i").jpg"
    [[ -f "$out" ]] && continue
    curl -sL "${url}=w1600-h1600" -o "$out"
    printf '.'
  done <<< "$urls"
  echo
fi

# Normalize to JPEG at 1600px max and build 600px thumbnails (macOS sips).
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for f in "$dir"/full/*; do
  [[ -f "$f" ]] || continue
  base="$(basename "${f%.*}" | tr '[:upper:] ' '[:lower:]-')"
  name="$base.jpg"
  thumb="$dir/thumbs/$name"
  # Already processed (named *.jpg exactly and has a thumbnail)
  [[ "$(basename "$f")" == "$name" && -f "$thumb" ]] && continue
  # Convert via a temp file: macOS filenames are case-insensitive, so
  # writing x.jpg over x.JPG and then deleting x.JPG would lose the photo.
  sips -s format jpeg -s formatOptions 85 -Z 1600 "$f" --out "$tmp/$name" >/dev/null
  rm "$f"
  mv "$tmp/$name" "$dir/full/$name"
  sips -s format jpeg -s formatOptions 75 -Z 600 "$dir/full/$name" --out "$thumb" >/dev/null
done

echo "Done: $(ls "$dir/full" | wc -l | tr -d ' ') photos in assets/gallery/$slug"
echo "Now add '$slug' to _data/gallery.yml"
