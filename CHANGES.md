# Exact changes made to a working install

Verified against a live install (`C:\Games\Zomb's Lair\Stratosphere`,
Windows 11, Intel iGPU, 1920×1200 desktop). Compared by timestamp and SHA256
before/after; the game binary itself was never patched.

## Changed / added in the game folder

| File | Change |
| --- | --- |
| `ddraw.dll` | Replaced the bundled 2016-era DDrawCompat (404,480 bytes) with DDrawCompat **v0.7.2** (3,653,632 bytes, SHA256 `94895CF6EDE8FD0F74EE1447FDC08B7044A9C65A1A25A49A4DF893A0370975A3`), fetched from the official GitHub release zip (SHA256 `A932A4DCB2100552B6918FD4A3CC7DE138BB97448BBCA2A7051954993A397B39`). |
| `_backup_original_wrapper\ddraw.dll` | New folder holding the original bundled wrapper (SHA256 `B59B7398193AEF23C6E2B2EDD0A0A25D78B8D3E2DF54AE5562BC1E63A0CAD4A5`), used by the uninstaller. |
| `DDrawCompat.ini` | New file with the settings below. |
| `DDrawCompat-strat.log` | Runtime log written by the wrapper (deleted on reinstall; safe to delete anytime). |
| `SaveGame\*.a` | Save files written by the game itself during play — not part of the fix. |

Final `DDrawCompat.ini`:

```ini
LogLevel = info
FullscreenMode = exclusive
DisplayResolution = 1920x1080
DisplayAspectRatio = display
DisplayFilter = bilinear(25)
AltTabFix = keepvidmem(0)
VertexFixup = cpu
```

## Explicitly NOT changed

- `strat.exe` — untouched (1998 timestamp; SHA256
  `3FCE37909A78FC82A9C532A4F5CA06817E6A1C6774DAFB8D718A607875D5DE92`). No
  binary patching was needed or performed.
- `Launch.exe`, `Start Stratosphere.exe`, `smackw32.dll`, `Current.str`,
  `Default.str`, `patch000.zpr`, `fmv\*.fmv`, `data\`, `forts\` — untouched.
- No compatibility shims were registered (`AppCompatFlags\Layers` has no
  entries for the game; none are needed with DDrawCompat).
- No desktop shortcut was created or modified.

## How the fix was derived (why these settings)

1. The bundled wrapper flickers on modern drivers → upgraded to DDrawCompat
   v0.7.2 (flicker gone; menu and 3D render correctly).
2. Forcing borderless 1920×1080 on a 1920×1200 desktop made the palettized
   (P8) intro videos present as black/garbled and broke 3D texturing
   (black terrain, grey sky).
3. Reverting to pure borderless defaults fixed the menu but the P8 video
   presentation stayed broken (only a garbled sliver) — the problem is
   borderless palettized presentation itself, not the resolution.
4. **Exclusive fullscreen** presents both the P8 videos and the HAL 3D view
   correctly. Adding `DisplayResolution = 1920x1080` +
   `DisplayAspectRatio = display` then gives true 1080p stretched to fill,
   verified in-game (textured terrain, full-width HUD, running objectives).
5. Side finding, original engine behaviour: the FMV frame pump returns
   early unless the game window has keyboard focus, and the window
   minimizes on focus loss — so the video freezes/blacks out whenever the
   game is alt-tabbed away from. Not a wrapper bug; click the window to resume.
6. Alt+Tab wedge fix: in exclusive fullscreen without `AltTabFix`, alt-tabbing
   away and back left the game black-screened with cursor trails, then wedged
   (`Responding=False`, every thread waiting, log line
   `ERROR: Tick timer failed`) — its restore-after-vidmem-loss path never
   completed, and the hung fullscreen mouse hook held system mouse input
   until the process was killed/rebooted. Adding
   `AltTabFix = keepvidmem(1)` (prevents vidmem surface loss on minimize)
   was verified with two full away/back cycles at mission stage: away →
   minimized, desktop mode restored, still responding; back → foreground,
   1920×1080 mode resumed, responding, real mouse click accepted, CPU
   advancing, no timer errors in the log.
7. HUD flicker/cursor staining after return (with keepvidmem(1)): the 3D view
   was fine but HUD panels flickered and the software cursor stayed stamped
   ("staining") on the panels. `PresentDelay = on(10)` was tested over a full
   alt-tab cycle and did not help. Changed to `keepvidmem(0)`: non-primary
   surfaces still survive minimize (menu-stage away/back cycle clean, log
   clean), but the primary surface — the one HUD/cursor are composited on —
   is lost and recreated cleanly on return instead of kept stale. If HUD
   flicker persists, the next candidate is `AltTabFix = noactivateapp(1)`.
8. Alt+Tab speed: `DisplayResolution = 1920x1080` on a 1920x1200 desktop
   forced a display-mode switch on every Alt+Tab (measured up to ~8 s until
   the desktop mode was restored). Changed to `DisplayResolution = desktop`:
   metrics never change during Alt+Tab, and restore-to-foreground measured
   73-93 ms over three cycles. Trade-off: the 4:3 image is stretched to the
   desktop aspect (16:10 here) instead of exactly 1920x1080.
9. Mouse trapped after Alt+Tab: the game calls ClipCursor to confine the
   pointer to its 640x480 logical window and sometimes does not release it on
   minimize (reproduced 1 in 5 cycles; clip stayed at (0,0,640,480) while the
   game was minimized). An external ClipCursor(NULL) releases it system-wide
   (verified), so `strat-watchdog.ps1` + `play-fixed.bat` now ship: the
   watchdog clears any confinement while the game is not foreground and exits
   with the game. Installer copies both into the game folder.
10. Ground texture overlapping the surrounding mountains: the 3D stage
    already used a 24-bit depth buffer (X8D24 per the log), so this was not
    plain z precision. `VertexFixup = cpu` makes DDrawCompat apply its
    vertex fixups (including invalid Z/RHW coordinate correction) on the
    CPU instead of the GPU - the GPU path is documented as "slightly less
    accurate, which may cause minor 3D graphical artifacts in rare cases".
    Confirmed fixed by the user in a mission. Vertex buffers are in system
    memory by default (VertexBufferMemoryType=sysmem), which the CPU path
    requires.
