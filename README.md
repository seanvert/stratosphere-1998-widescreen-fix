# Stratosphere — Modern Windows Fix

A one-script fix that makes the 1998 game **Stratosphere** (`strat.exe`) run
properly on modern Windows: no flicker, working intro/cutscene videos, and
widescreen **1920×1080 fullscreen**.

> You must own a legitimate copy of the game. This repository contains no
> game files and no prebuilt wrapper binary — the installer downloads the
> wrapper from its official upstream release and verifies its SHA256.

## Symptoms this fixes

- Heavy screen flicker in-game (the wrapper bundled with the Zomb's Lair
  release is a 2016-era DDrawCompat build that misbehaves on current drivers).
- Black screen during the intro/logo videos (`fmv\*.fmv` are 8-bit
  palettized Smacker movies; borderless presentation of palettized surfaces
  renders black/garbled in current DDrawCompat).
- Black/grey untextured terrain when forcing a borderless 1080p mode on a
  1920×1200 desktop.
- After Alt+Tab away and back: black screen, cursor trails/ghosts, and the
  game wedging (not responding) — in a fullscreen mouse-hook it can even hold
  the mouse hostage system-wide until the process is killed.
- Stretched or letterboxed 4:3 image instead of a full widescreen picture.
- Ground texture overlapping / z-fighting with the surrounding mountains
  (the GPU vertex-fixup path is slightly inaccurate; `VertexFixup = cpu`
  applies the Z/RHW fixes on the CPU instead).

## The fix (exactly what changes)

Only two files are placed in your game folder; no game executable or data
file is modified:

1. **`ddraw.dll`** → replaced with [DDrawCompat v0.7.2](https://github.com/narzoul/DDrawCompat/releases/tag/v0.7.2)
   (official release zip, SHA256-verified). Any previous `ddraw.dll` is first
   backed up to `_backup_original_wrapper\ddraw.dll`.
2. **`DDrawCompat.ini`** → exclusive fullscreen at 1920×1080 stretched to fill:

   ```ini
   LogLevel = info
   FullscreenMode = exclusive
   DisplayResolution = desktop
   DisplayAspectRatio = display
   DisplayFilter = bilinear(25)
   AltTabFix = keepvidmem(0)
   VertexFixup = cpu
   ```

   `DisplayResolution = desktop` matters for Alt+Tab: the game runs at your
   desktop resolution, so switching away never changes the display mode and
   Alt+Tab is nearly instant. With an explicit resolution (e.g. `1920x1080`
   on a 1920x1200 desktop) each Alt+Tab performs a full mode switch, which
   measured as up to ~8 s of black screen before the desktop came back;
   at desktop resolution the game window is restored in ~80 ms.

Exclusive mode is the key part: it presents the palettized video surfaces and
the 3D view through a real fullscreen flip instead of the borderless path
that renders them black. `DisplayAspectRatio = display` stretches the 4:3
image to fill 16:9, and `DisplayFilter = bilinear(25)` smooths the upscale
slightly (25% blend). `AltTabFix = keepvidmem(0)` keeps the game's
non-primary video surfaces (textures) across minimize from exclusive
fullscreen — so it restores instead of black-screening/wedging — while
letting the primary surface be lost and recreated cleanly on return, which
avoids stale-surface HUD flicker and cursor "staining" on the HUD panels.

## Install

Prerequisite: your existing Stratosphere install (any release that contains
`strat.exe` + `smackw32.dll`). The game is normally launched through
`Start Stratosphere.exe` in the game folder.

```powershell
git clone https://github.com/seanvert/stratosphere-1998-widescreen-fix.git
cd stratosphere-1998-widescreen-fix
powershell -ExecutionPolicy Bypass -File .\install-fix.ps1
```

Or just double-click `install-fix.bat`. The script auto-detects the game
folder (override with `-GameDir "D:\Games\Stratosphere"`). By default the
game runs at your desktop resolution (smoothest Alt+Tab); pass
`-Resolution 1920x1080` if you prefer an exact resolution and can live with a
slower Alt+Tab.

Then launch the game with **play-fixed.bat** from the game folder (it also
starts the cursor watchdog described below). Launching `Start Stratosphere.exe`
directly still works, just without the watchdog.

### Mouse gets trapped after Alt+Tab?

The game confines the mouse pointer to its small logical window while active
and sometimes fails to release it when minimized - after Alt+Tab the pointer
can be stuck in a tiny corner rectangle ("the mouse doesn't work anymore").
`strat-watchdog.ps1` (started by `play-fixed.bat`, exits with the game)
watches for that and releases the confinement whenever the game isn't the
foreground window.

### Manual install

1. Download `DDrawCompat-v0.7.2.zip` from the
   [official v0.7.2 release](https://github.com/narzoul/DDrawCompat/releases/tag/v0.7.2)
   (SHA256 `a932a4dcb2100552b6918fd4a3cc7de138bb97448bbca2a7051954993a397b39`).
2. Copy its `ddraw.dll` into the game folder (back up the old one first).
3. Copy this repo's `DDrawCompat.ini` into the game folder.
4. Launch via `Start Stratosphere.exe`.

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall-fix.ps1
```

Restores the original `ddraw.dll` from `_backup_original_wrapper\` and
removes `DDrawCompat.ini`. Save games are untouched.

## Notes & troubleshooting

- **Brief black screen on launch/alt-tab is normal** in exclusive fullscreen:
  the display mode switches to 1920×1080 while the game runs and switches
  back on exit. Alt-tabbing hides the game until you click back into it.
- **The intro video only advances while the game window has focus.** This is
  original engine behaviour (its frame pump bails out unless its window is
  the focused one) — if the video looks frozen/black, click on the game
  window first. Pressing **Space** skips videos.
- Prefer borderless (e.g. for recording)? Change `FullscreenMode` to
  `borderless` in `DDrawCompat.ini` — but be aware the palettized videos and
  some 3D texturing break again in that mode (that's why this fix uses
  exclusive).
- Prefer letterboxed 4:3 instead of stretched 16:9? Set
  `DisplayAspectRatio = app`.
- Diagnostics: set `LogLevel = debug` in `DDrawCompat.ini`; the wrapper then
  writes `DDrawCompat-strat.log` next to `strat.exe`.
- Tested on Windows 11 (build 26300) with Intel integrated graphics; the
  upstream wrapper supports Windows 8+ generally.

## Credits / licensing

- Fix scripts, config and docs in this repo: MIT (see `LICENSE.txt`).
- DDrawCompat is a separate project by **narzoul**, licensed under GPLv3.
  It is **not** redistributed here; the installer fetches it from the
  official GitHub release and verifies its hash. See
  <https://github.com/narzoul/DDrawCompat>.
- Stratosphere © 1998 Kodiak Interactive. This is an unofficial fan fix,
  not affiliated with the rights holders.
