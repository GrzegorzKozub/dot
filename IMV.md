# Plan: replace imv with mpv as the image viewer

Status: tried on `player`, on GNOME (4K at 200%) and on Windows 11 (2026-12-30), then undone
on both. Not applied.

## Why

- imv can't size its window to the image, only a fixed `width` / `height`
- mpv resizes the window to each image, has no ui, and is already set up here

`mvi` is not a program, just mpv with another config dir, so video settings stay separate:

```sh
mpv --config-dir=$XDG_CONFIG_HOME/mvi <file>
```

## Steps

### 1. Add `mvi/mvi/mpv.conf`

```conf
# mpv as an image viewer: mpv --config-dir=$XDG_CONFIG_HOME/mvi

vo = gpu-next
gpu-api = opengl # vulkan takes much longer to start on nvidia
ytdl = no
image-display-duration = inf

# browse images from the same directory

autocreate-playlist = same
directory-filter-types = image
loop-playlist

# window

no-border
autofit-larger = 90%x90%

# osd

no-osc
no-osd-bar
```

### 2. Add `mvi/mvi/input.conf`

```conf
ESC quit

# browse

RIGHT playlist-next
LEFT playlist-prev

# zoom & pan (also ctrl+wheel & ctrl+drag)

UP add video-zoom 0.1
DOWN add video-zoom -0.1
h add video-pan-x 0.05
l add video-pan-x -0.05
k add video-pan-y 0.05
j add video-pan-y -0.05
0 set video-zoom 0; set video-pan-x 0; set video-pan-y 0
```

### 3. Link it

Add `mvi` after `mpv` in the first `stow` list in `links.sh`, then run `./links.sh`.

### 4. Use it in yazi

In `yazi/yazi/yazi.toml` (separate repo), replace the linux `open_image` entry:

```toml
{ run = "mpv --config-dir=$XDG_CONFIG_HOME/mvi %s1", orphan = true, desc = "Open", for = "linux" },
```

It was `imv -n %s1 .`. For Windows see [below](#windows). Run `links.sh` on each machine
that gets this change, or images open with mpv's default settings.

### 5. Optional

- zsh alias: `alias mvi='mpv --config-dir=$XDG_CONFIG_HOME/mvi'`
- niri: `open-floating true` window rule, since tiling probably overrides the size (untested)
- drop imv: `imv/` and its entry in `links.sh`

## Findings

- Startup until the window is set up, 1600x900 png, RTX 5090: vulkan ~820 ms,
  opengl ~170-200 ms, `vo = wlshm` ~105 ms (cpu drawing). imv was not timed.
- The window can't stay centered while resizing per image on GNOME: wayland apps can't
  position their windows. `auto-window-resize = no` keeps the window fixed at the first
  image's size and centers the others inside it. Tried it, preferred fitting.
- In two test runs the image advanced by itself. Not reproduced in 12 more runs, probably
  stray key presses reaching the test window.
- Untested idea for centering on GNOME: run under xwayland, where apps can position their
  windows, with `--gpu-api=opengl --gpu-context=x11egl`. May be blurry at 200% unless the
  `xwayland-native-scaling` experimental feature is on. Otherwise a small GNOME extension
  could re-center the window.

## Windows

Replaces ImageGlass. Resizing to fit each image works well here: mpv can position its own
window, so it stays centered.

### 1. Add `mvi` config

Put it in `D:\Users\Greg\AppData\Roaming\mvi` and link it like the other apps. A junction
doesn't need admin, a symlink does:

```powershell
New-Item "$env:APPDATA\mvi" -ItemType Junction -Target 'D:\Users\Greg\AppData\Roaming\mvi'
```

`input.conf` is the same as above. `mpv.conf` has no `gpu-api` and adds `window-corners`:

```conf
# mpv as an image viewer: mpv --config-dir=%APPDATA%\mvi

vo = gpu-next
ytdl = no
image-display-duration = inf

# browse images from the same directory

autocreate-playlist = same
directory-filter-types = image
loop-playlist

# window

no-border
window-corners = round # windows only, or roundsmall
autofit-larger = 90%x90%

# osd

no-osc
no-osd-bar
```

To deploy it to other machines, `mvi` also has to be added to the `Win` repo.

### 2. Use it in yazi

In `yazi.toml`, replace the windows `open_image` entry and keep ImageGlass for what mpv
can't open:

```toml
open_image = [
  { run = "imv -n %s1 .", desc = "Open", for = "linux" },
  { run = 'mpv --config-dir="%APPDATA%\mvi" %s1', orphan = true, desc = "Open", for = "windows" },
]
open_image_alt = [ # not supported by mpv
  { run = "imv -n %s1 .", desc = "Open", for = "linux" },
  { run = 'D:\Apps\ImageGlass\ImageGlass.exe %s1', orphan = true, desc = "Open", for = "windows" },
]
```

Add this rule before the `image/*` one:

```toml
{ url = "*.{psd,svg}", use = ["open_image_alt", "reveal"] },
```

Optional key in `keymap.toml` to open the hovered image in ImageGlass (not tried in yazi):

```toml
{ on = [".", "i"], run = '''shell 'D:\Apps\ImageGlass\ImageGlass.exe %h' --orphan''', desc = "ImageGlass", for = "windows" },
```

yazi runs openers with `cmd.exe` and leaves `%APPDATA%` alone, so it expands.

### Findings

- Run time of mpv showing one 1920x1080 png and quitting, RTX 5090, after the first run:
  d3d11 (the default) ~260-270 ms, opengl ~265-285 ms, vulkan ~845 ms. So `gpu-api` can
  stay unset.
- Formats: avif, bmp, gif, heic, ico, jpg, jxl, png, tiff and webp open. svg doesn't (no
  decoder in this build). The one psd tried, made with ImageMagick, failed too.
- mpv vs ImageGlass, from running the yazi command to the image being on screen. Only 2 runs
  per image, a longer benchmark was stopped:

  | | mpv | ImageGlass |
  | --- | --- | --- |
  | `arch.png` 1920x1080, 23 KB | ~290 ms | ~340 ms |
  | `fall75.png` 5120x2880, 16.5 MB | ~435 ms | ~750 ms |
  | memory | 100-156 MB | 774-970 MB |

- Look: no visible color difference. Downscaling is nearly the same, ImageGlass is slightly
  more jagged (it's set to `LinearMipmapNearest`). ImageGlass uses almost the full screen
  height, mpv stops at 90% because of `autofit-larger`.
- Not compared: zooming in and the time to switch to the next image.

## Alternative

qView (`qview` in the cachyos repo, also on Windows): a real image viewer with a title bar.
Set "Window matches image size" to apply every time. Not tried.
