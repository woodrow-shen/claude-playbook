---
name: ra2-reference-video-frames
description: Pull frames from a stock RA2 gameplay video (YouTube) with yt-dlp + ffmpeg to compare a visual effect against stock
---

# Reference Video Frames (yt-dlp + ffmpeg)

Use this when the user points at a stock RA2 video (for example a
YouTube link with a timestamp) to show how an effect should look:
lasers, sonic waves, explosions, animations. Download only the time
window around the moment, extract frames, crop the game area, and look
at the PNGs with the Read tool.

## Rules

- Install nothing system-wide. Use a virtual environment in the
  session scratchpad directory. Neither tool is installed on the host.
- Downloaded media is untrusted data: keep it in its own directory
  under the scratchpad; never commit it or copy it into `assets/` or
  `docs/`.
- Download only the needed section (`--download-sections`), never the
  whole video.
- Use Python PIL for image work; ImageMagick `convert` is not
  installed.

## Step 1: Virtual environment (once per session)

```bash
SP=<scratchpad directory>
python3 -m venv "$SP/ytenv"
"$SP/ytenv/bin/pip" install -q yt-dlp imageio-ffmpeg
FF=$("$SP/ytenv/bin/python" -c "import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())")
```

`imageio-ffmpeg` ships a static ffmpeg binary; `$FF` is its path.

## Step 2: Download the time window

```bash
mkdir -p "$SP/yt"
"$SP/ytenv/bin/yt-dlp" -q --no-playlist \
  -f "bv*[height<=720][ext=mp4]/b[height<=720]" \
  --ffmpeg-location "$FF" \
  --download-sections "*5:20-5:45" \
  -o "$SP/yt/clip.%(ext)s" "https://youtu.be/<VIDEO_ID>"
```

- Quote the `-o` template: an unquoted `%(ext)s` is a bash syntax
  error.
- Take the window from the link's `t=` (seconds): `t=325` is 5:25,
  so download about 5 s before to 20 s after.
- A 25 s 720p section takes several minutes (section cutting
  re-encodes). Run it with `run_in_background: true` or a long
  timeout.

## Step 3: Extract frames

```bash
mkdir -p "$SP/ytf"
"$FF" -loglevel error -i "$SP/yt/clip.mp4" -vf fps=4 "$SP/ytf/f_%03d.png"
```

4 fps finds the moment; for a short effect (a laser lasts 15 game
frames, 0.5 s) re-extract a 1-2 s window at the full frame rate with
`-ss <start> -t <length>` before `-i`.

## Step 4: Contact sheet, then crop

Many videos show the game in a small panel. Build a contact sheet to
find the frames, then crop the game panel at full resolution:

```python
from PIL import Image
import glob
fs = sorted(glob.glob(f"{SP}/ytf/f_*.png"))
w, h = 320, 180
for s in range(0, len(fs), 20):
    sheet = Image.new("RGB", (w * 5, h * 4))
    for i, f in enumerate(fs[s:s + 20]):
        sheet.paste(Image.open(f).convert("RGB").resize((w, h)), ((i % 5) * w, (i // 5) * h))
    sheet.save(f"{SP}/ytf/sheet_{s // 20}.png")
# then: Image.open(frame).crop((x0, y0, x1, y1)).resize(..., Image.NEAREST)
```

Read the sheet, pick the frames, crop and enlarge the region of
interest, and compare it with an `AUTO_*` screenshot of the same
effect from our build.

## What to note when comparing

- Colour and brightness (stock lasers and waves are additive: they
  brighten toward white on light ground).
- Width in game pixels (account for the video's scaling: the game
  panel is often 800x600 shrunk into the frame).
- Duration (count frames at full rate) and what happens at impact
  (flashes, shrapnel, anims).
