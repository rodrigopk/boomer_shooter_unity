**Alpha build: expect bugs.** Feedback and bug reports are welcome in the
[issue tracker](https://github.com/rodrigopk/boomer_shooter_unity/issues).

## Downloads

| Platform | File |
|----------|------|
| macOS 11+ (Apple Silicon and Intel) | `boomer-shooter-{{VERSION}}-macos.zip` |
| Linux x86_64 (OpenGL 3.3) | `boomer-shooter-{{VERSION}}-linux-x86_64.tar.gz` |

`SHA256SUMS` lists checksums for both files (`shasum -a 256 -c SHA256SUMS`).

## macOS

1. Unzip and move `BoomerShooterGame.app` to *Applications* (or anywhere).
2. Open it. macOS will refuse the first time, because alpha builds are not notarized by Apple.
3. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**
   next to *BoomerShooterGame*. Confirm.

   Or in Terminal: `xattr -dr com.apple.quarantine /path/to/BoomerShooterGame.app`

## Linux

```sh
tar xzf boomer-shooter-{{VERSION}}-linux-x86_64.tar.gz
cd boomer-shooter-{{VERSION}}-linux-x86_64
./BoomerShooterGame.x86_64
```

## Controls

| Action | Input |
|--------|-------|
| Move | `W` `A` `S` `D` |
| Look | Mouse |
| Jump | `Space` |
| Cast spell (hold for Ice Cone) | Left mouse button |
| Switch to Firebolt / Ice Cone / Lightning | `1` / `2` / `3` |
| Interact (switches) | `E` |
| Pause / resume or go back from Controls | `Esc` |
| Select / confirm | Left click, `Enter` or `Space` |

The game starts fullscreen.
