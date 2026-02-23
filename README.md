# OMORI — Apple Silicon Mac Patch

Complete patch script for playing **OMORI** (Steam) on Mac **M1 / M2 / M3** (Pro, Max, Ultra).

## Issues fixed

| Problem | Cause | Solution applied |
|---|---|---|
| Crash on startup / black screen | nw.js compiled for Intel x86_64 | Replacement with native nw.js v0.77.0 arm64 |
| TypeError when saving | `fs.writeFile` deprecated in Node v20+ | Node.js polyfill that restores expected behavior |
| “NW.js profile incompatible” error | Cache conflict between nw.js versions | Automatic profile cleanup |
| Unstable full screen | nw.js 0.77 bug on ARM64 | Resizable window + optimal dimensions |

## Prerequisites

- An Apple Silicon Mac (M1, M2, M3, or Pro/Max/Ultra variants)
- **Steam** installed with **OMORI** downloaded
- OMORI launched at least **once** via Steam (even if it crashes, this is normal)
- An internet connection (to download the patch components)

## Installation

```bash
#1. Make the script executable
chmod +x omori-mac-fix.sh

#2. Run the full patch
./omori-mac-fix.sh --patch

#3. Launch OMORI via Steam — that's it!
```

## Available controls

```
./omori-mac-fix.sh --patch            Apply the full patch (recommended)
./omori-mac-fix.sh --restore          Restore the original version from the backup
./omori-mac-fix.sh --clean-profiles   Cleans NW.js profiles (fixes profile error)
./omori-mac-fix.sh --fix-fullscreen   Fixes full-screen configuration
./omori-mac-fix.sh --status           Displays the current status of OMORI
./omori-mac-fix.sh --help             Displays this help
```

## Detailed guide

### Apply the patch (`--patch`)

This is the main command. It performs all of the following operations automatically:

1. Verifies that your Mac is Apple Silicon (arm64)
2. Verifies that OMORI is installed via Steam
3. Creates a **full backup** of `OMORI.app`
4. Downloads and installs **nw.js v0.77.0** compiled natively for arm64
5. Downloads and installs **Greenworks** recompiled for arm64 (Steam integration)
6. Update **Steamworks** to version 1.53a
7. Install the **Node.js polyfill** (fixes the save bug)
8. Clean up old NW.js profiles (prevents profile error)
9. Optimize `package.json` (resizable window, correct dimensions)

### Restore the original version (`--restore`)

If the patch causes a problem or if you want to revert back:

```bash
./omori-mac-fix.sh --restore
```

The backup created during the patch will be used to restore `OMORI.app` to its original state.

**Alternative**: You can also verify the integrity of the files via Steam:
> Steam → OMORI → Properties → Local Files → Verify Integrity of Game Files

Clean NW.js profiles (`--clean-profiles`)

If you see the error message *“Your profile cannot be used because it is from a newer version of NW.js”*, run:

```bash
./omori-mac-fix.sh --clean-profiles
```

Deleted profiles will be automatically recreated the next time the game is launched.

### Fix full screen  (`--fix-fullscreen`)

The native full screen mode in nw.js 0.77 is unstable on ARM64 (it activates and then immediately deactivates). This command makes the window resizable so you can enlarge it manually:

```bash
./omori-mac-fix.sh --fix-fullscreen
```

**Tip**: Try `Cmd+F` or `Alt+Enter` in-game to switch to full screen. If it flickers, stay in windowed mode and simply maximize the window.

### Check the condition of your installation (`--status`)

To diagnose your installation and see what is patched and what is not:

```bash
./omori-mac-fix.sh --status
```

## Important notes

- **After a Steam update for OMORI**: rerun `./omori-mac-fix.sh --patch` because Steam replaces patched files with the originals.
- **After Steam integrity verification**: same thing, rerun the patch.
- **Mac Intel**: this script is not necessary. OMORI runs natively on Intel Macs. The script will refuse to run if the architecture is not arm64.
- **Game saves**: your progress saves are not affected by the patch. They are stored separately by Steam.

## Credits

This script is based on the work of:
- [Snowp](https://github.com/SnowpMakes/omori-apple-silicon) — original nw.js arm64 + greenworks patch
- [nift4](https://github.com/nift4/77Loader) — 77Loader (alternative with mod support)

## License

Script provided as is, without warranty. Use at your own risk.
