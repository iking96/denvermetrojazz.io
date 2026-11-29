---
name: import-gallery-album
description: Import a shared Google Photos album into the website's Gallery page. Use when the user shares a photos.app.goo.gl / photos.google.com album link, a folder of downloaded photos, or asks to add photos or an album to the gallery.
---

# Import a gallery album

The Gallery page (`gallery.html`) renders every album listed in `_data/gallery.yml`.
Each album's photos live in `assets/gallery/<slug>/full/` (max 1600px) and
`assets/gallery/<slug>/thumbs/` (max 600px, same filenames). The page finds the
photos automatically; you only add the folder and the yml entry.

## Steps

1. **Read the album title and count before importing anything.**

   ```bash
   curl -sL -A 'Mozilla/5.0' '<album-url>' -o "$SCRATCH/album.html"
   grep -oE '<meta property="og:title" content="[^"]*"' "$SCRATCH/album.html"
   grep -oE '\["https://lh3\.googleusercontent\.com/pw/[A-Za-z0-9_-]+",[0-9]+,[0-9]+' "$SCRATCH/album.html" \
     | sed -E 's/",.*//' | sort -u | wc -l
   ```

   If the count is 0, the album isn't shared by link (or Google changed the page);
   use the fallback below.

2. **Match it to a show.** Look the event up in `_data/shows.yml` and use the show's
   title, date, and venue. Don't trust the date in the Google album title: the
   album-title dates have proven unreliable (typos, upload dates). If no show matches,
   or the album date and the show date disagree, use your best guess and tell the user.

3. **Pick a slug**: `kebab-case-event-name-YYYY`, e.g. `highlands-street-fair-2026`.
   Add a qualifier if the same event happens twice in a year (`-combo`, `-june`).

4. **Import**:

   ```bash
   _scripts/import_album.sh <slug> '<album-url>'
   ```

   It downloads at 1600px, converts to JPEG, and makes 600px thumbnails. It is safe
   to re-run (existing photos are skipped).

5. **Curate to the best ~10.** The gallery shows a highlight reel, not the whole
   album; the "See the full album on Google Photos" link covers the rest. Albums with
   10 or fewer photos are kept whole.
   - Build labeled contact sheets of `thumbs/` (e.g. a small PIL script writing a
     6-column grid with each filename stamped on it, into the scratchpad) and look at
     every sheet.
   - Pick ~10: lead with a wide establishing shot (band + venue/banner/crowd), then
     mix sections and soloists, include a crowd or atmosphere shot and the group photo
     if there is one. Skip near-duplicates, blurry or badly lit frames, backstage
     candids, and anyone who isn't performing (audience members, kids, staff).
   - Move the originals out to a scratchpad backup, then copy the picks back as
     `01.jpg`, `02.jpg`, … in display order, in both `full/` and `thumbs/`
     (the page sorts by filename).
   - Tell the user which you picked; they can ask to swap any.

6. **Add the entry** to `_data/gallery.yml`. Big band albums lead, roughly newest first; combo-only albums go in the middle of the list (the site focuses on the big band):

   ```yaml
   - slug: highlands-street-fair-2026
     title: Highlands Street Fair
     date: 2026-06-20
     location: Julian St & 32nd Ave, Denver
     album_url: https://photos.app.goo.gl/...
   ```

7. **Verify**:
   - Every image is a valid JPEG:
     `for f in assets/gallery/<slug>/*/*.jpg; do sips -g format "$f" | grep -q jpeg || echo BAD $f; done`
   - `full/` and `thumbs/` hold the same filenames.
   - Look at 1–2 thumbnails (convert to PNG with `sips` into the scratchpad and Read
     them) to confirm they're the right event.
   - `bundle exec jekyll build` succeeds and `_site/gallery.html` has the new album's
     photos. If a `jekyll serve` is already running on :4000 (the user often has
     one), curl `http://localhost:4000/gallery` instead of starting another.

8. **Report**: album title, slug, photo count, folder size, and any date or title
   guesses you made. Don't commit or push unless asked.

## Fallback: downloaded photos

If the link import fails, ask the user to open the album in Google Photos, choose
⋮ → **Download all**, unzip it, and give you the folder path. Then:

```bash
mkdir -p assets/gallery/<slug>/full
cp "<folder>"/*.{jpg,jpeg,JPG,JPEG,png,PNG,heic,HEIC} assets/gallery/<slug>/full/ 2>/dev/null
_scripts/import_album.sh <slug> --thumbs-only
```

`--thumbs-only` converts everything (including HEIC/PNG) to 1600px JPEG and builds
the thumbnails. Videos are not supported; skip them.

## Watch out for

- **Repo size.** Each photo is ~400 KB at full size, so curating keeps an album near 5 MB. GitHub Pages sites should stay
  under 1 GB. Check `du -sh assets/gallery` and warn the user past ~500 MB. 
- **Privacy.** Anything imported becomes public on the website. If an album looks
  like it includes rehearsals, kids, or private events, ask before importing.
- **Removing an album**: delete its `assets/gallery/<slug>` folder and its yml entry.
