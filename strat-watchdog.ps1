<#
.SYNOPSIS
    Releases the mouse-cursor clip that Stratosphere leaves behind when it
    loses focus while in fullscreen.

.DESCRIPTION
    The game calls ClipCursor to confine the pointer to its (small, logical)
    window while active, and sometimes fails to release it when it is
    minimized by Alt+Tab. The pointer then stays trapped in a tiny corner
    rectangle - the mouse "doesn't work in the system" anymore - even though
    the game is no longer in front.

    This watchdog runs alongside the game, and whenever the game process is
    not the foreground window, it clears any cursor confinement with
    ClipCursor(NULL). It exits by itself shortly after the game exits.
#>
$ErrorActionPreference = "SilentlyContinue"

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class CursorClipFix {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool GetClipCursor(out RECT rect);
    [DllImport("user32.dll")] public static extern bool ClipCursor(IntPtr rect);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
}
"@

function Get-FullScreenRect {
    [CursorClipFix+RECT]$r = New-Object CursorClipFix+RECT
    $r.Right  = [CursorClipFix]::GetSystemMetrics(0)   # SM_CXSCREEN
    $r.Bottom = [CursorClipFix]::GetSystemMetrics(1)   # SM_CYSCREEN
    return $r
}

$gameMissingSince = $null
while ($true) {
    $game = Get-Process strat -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) {
        if ($null -eq $gameMissingSince) { $gameMissingSince = Get-Date }
        elseif ((Get-Date) - $gameMissingSince -gt [TimeSpan]::FromSeconds(15)) {
            # game is gone: release anything it may have left behind, then exit
            [CursorClipFix]::ClipCursor([IntPtr]::Zero) | Out-Null
            break
        }
    } else {
        $gameMissingSince = $null
        $fg = [CursorClipFix]::GetForegroundWindow()
        $fgPid = [uint32]0
        [CursorClipFix]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null
        if ($fgPid -ne [uint32]$game.Id) {
            [CursorClipFix+RECT]$clip = New-Object CursorClipFix+RECT
            if ([CursorClipFix]::GetClipCursor([ref]$clip)) {
                $full = Get-FullScreenRect
                if ($clip.Left -ne 0 -or $clip.Top -ne 0 -or
                    $clip.Right -ne $full.Right -or $clip.Bottom -ne $full.Bottom) {
                    [CursorClipFix]::ClipCursor([IntPtr]::Zero) | Out-Null
                }
            }
        }
    }
    Start-Sleep -Milliseconds 250
}
