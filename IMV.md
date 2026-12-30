# Plan: replace imv with mpv as the image viewer

Status: tried on `player` (GNOME, 4K at 200%), then undone. Not applied.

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

It was `imv -n %s1 .`. Windows stays on ImageGlass. Run `links.sh` on each machine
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

## Alternative

qView (`qview` in the cachyos repo, also on Windows): a real image viewer with a title bar.
Set "Window matches image size" to apply every time. Not tried.
