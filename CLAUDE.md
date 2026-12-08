# Portfolio video embeds — maintenance guide

This folder is a git repo published with **GitHub Pages**. It hosts small, silent, looping MP4s that the owner embeds in their **Notion portfolio** with `/embed`. The page has no player controls, so the videos look like part of the page.

Claude Code loads this file automatically in this folder. Read it before you change anything here.

## How it works

```
index.html        the player page; reads ?v=<slug> and plays videos/<slug>.mp4
videos/<slug>.mp4 compressed videos (the only video files that get published)
posters/<slug>.jpg first frame, shown while the video loads
add-video.sh      compress + commit + push + print the Notion URL
config.sh         compression settings and an optional custom site URL
.nojekyll         tells GitHub Pages to serve the files as they are
.gitignore        keeps raw/working videos in the root (/*.mp4, /*.mov, /source/) out of git
```

- Embed URL format: `https://<owner>.github.io/<repo>/?v=<slug>`. Lowercase the owner. The `.mp4` is optional.
- `index.html` accepts only `[A-Za-z0-9_-]` slugs, so external URLs and `../` paths are blocked.
- Background is `#191919`, which matches Notion's dark mode. The owner's Notion always loads in dark mode.
- Compression: H.264, no audio, `yuv420p`, TV colour range, `+faststart`, longest side capped at `MAX_SIDE` (1280, never upscaled, so portrait clips work), fps capped at `MAX_FPS` (30). It starts at CRF 24 and raises it by 2 until the file is under `MAX_MB` (5).

## Adding a video

```bash
./add-video.sh "/path/to/video.mp4" my-slug
```

The script works from any folder because it resolves paths from its own location. Flags:
- `--force` replaces an existing slug.
- `--no-push` commits only.

After pushing, it polls the live URL for up to 3 minutes and prints the embed URL.

Replacing a video under the same slug can show the old one for about 10 minutes, because of GitHub's CDN cache. Prefer a new slug such as `rosatom-process-v2`.

## Design rules for flexibility (keep these when editing)

1. **No absolute paths in any file.** Everything is relative to the repo root (`ROOT` in the script, relative URLs in `index.html`).
2. **The site URL is never hard-coded.** `add-video.sh` works it out from `git remote get-url origin`. Override it only with `PAGES_URL` in `config.sh`, for example when using a custom domain.
3. Settings live in `config.sh`, not in the script.

## Fixing things after a move or rename

| What changed | What breaks | Fix |
|---|---|---|
| This **folder moved or was renamed** on disk | Nothing | — |
| **GitHub repo renamed** | Old Notion embeds (URL contains the repo name). GitHub does **not** redirect Pages URLs. | `git remote set-url origin git@github.com:<owner>/<new>.git`, then update each Notion embed to the new base URL. List slugs with `ls videos`. |
| **GitHub username changed** | Same as above | Same as above |
| **A video file renamed** in `videos/` | That embed | Rename the matching poster too and update that Notion embed. Or rename it back. |
| **Custom domain added** | Nothing; old URLs redirect | Set `PAGES_URL` in `config.sh` |
| Pages turned off | All embeds | `gh api -X POST repos/<owner>/<repo>/pages -f "source[branch]=main" -f "source[path]=/"` |
| Pages not updating | New videos 404 | `gh api repos/<owner>/<repo>/pages/builds/latest`, or check the repo's Actions tab |

Useful checks:
```bash
git remote -v                                  # which repo this publishes to
gh api repos/{owner}/{repo}/pages --jq .html_url
curl -sI "<site>/videos/<slug>.mp4" | head -1  # expect HTTP/2 200
```

## Limits

- GitHub has a 100 MB hard limit per file. The Pages site has a soft limit of about 1 GB and about 100 GB of traffic a month.
- The repo is **public**, so anyone can download the videos.
- Every replaced video stays in git history and grows the repo. Use new slugs instead of overwriting.

## Planned, not built yet (the owner asked to do these after setup)

- Pause videos while they are off-screen (IntersectionObserver), to keep pages with several embeds smooth.
- Respect `prefers-reduced-motion` by showing the poster instead of the loop.

## Current state

- Repo: `AkifKazi/portfolio-media`, Pages served from `main` at `/`.
- Videos:
  - `rosatom-process`: 16:10 landscape. The source is `Hinoki Notebook/Rosatom portfolio/Process video/rosatom_process_sample_v1_1920x1200 copy.mp4`.
  - `rosatom-render-pass`: 16:10 landscape, 15 s. The source is `rosatom_render_pass.mp4` in this folder's root (git-ignored).
  - `lantern-makers`: portrait phone clip. The source is `Lantern_Makers.mov` in this folder's root (git-ignored).
- `rosatom_process_web.mp4` in the root was here before the setup. It is git-ignored and was never published.
