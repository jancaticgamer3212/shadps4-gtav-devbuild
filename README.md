# shadPS4 v0.21.0 — GTA V PS4 dev build fixes (Windows x64 + Linux x86-64)

Patches on top of [shadPS4](https://github.com/shadps4-emu/shadPS4) tag `v.0.21.0` (commit `11557f2`, "Until Mavethee Dawn") that get the **Grand Theft Auto V PS4 dev build from the 2014 asset leak** booting to in-world and playable.

Target title, as identified by the emulator:

```
Game id: CUSA00411  Title: Grand Theft Auto V
App Version: 01.00  eboot SDK version: 0x1700081 (1.700.601)
entry: game_orbis_release.elf (dev_ng branch)
video-out: A8R8G8B8Srgb 1920x1080, pitch 1920, tiling 0
```

**No game files, firmware, keys, assets or decryption tools are included or linked here.** This repository is emulator-side code only. You need your own copy of the dev build to use it.

Prebuilt binaries: see **Releases** — Windows x64 (`shadPS4.exe`) and Linux x86-64 (`shadps4-linux-x64-*.tar.gz`, Ubuntu 24.04 / glibc 2.39 / libstdc++ 14.2). The **GUI bundle** release (`v0.21.0-gtav.1-gui`) packs the Windows exe together with `setup-mounts.cmd/.ps1`, `install-launcher.cmd/.ps1` and a README.

---

## Verified environment

| | |
|---|---|
| OS | Windows 10 (19044) |
| CPU | Intel i7-10610U (4C/8T), 16 GB RAM, 4 GB pagefile |
| GPU | NVIDIA Quadro P520 4 GB, driver 582.42, Vulkan 1.4.312 |
| Emulator | shadPS4 v.0.21.0 + patches below, Release / clang-cl build |
| Output | 1920x1080, FSR off (1:1 with the guest's native scanout) |
| Result | boots to world at 1080p, ~17–22 FPS; longest uninterrupted run ~23 min, then the TDR reset described below |

Other GPUs/drivers may behave differently; the TDR issue below is driver/timeout dependent.

---

## Progress

| Story-mode load | In-world | Launcher (title screen) |
|---|---|---|
| ![Loading story mode, 50%](screenshots/2026-11-27-loading-story-mode.jpg) | ![First in-world render](screenshots/2026-11-27-in-world.jpg) | ![Title screen via the Qt launcher](screenshots/2026-11-28-launcher-title-screen.png) |
| Windowed run with the log console behind it: `sceNpParty*`, `sceSsl*` and `sceHttp*` stubs now return instead of spamming ERROR (problem 8). | First in-world render after fixes 1–4. Captured in a sub-1080p window, so the frame is bilinearly downscaled — see problem 4. | `shadPS4QtLauncher v420` running the patched binary installed through Version Manager. The **51 FPS** OSD here is the loading screen, not gameplay. |

[![Frame from the gameplay clip: Strawberry street, 16 FPS on the OSD](screenshots/2026-11-28-clip-poster.jpg)](https://github.com/jancaticgamer3212/shadps4-gtav-devbuild/raw/main/screenshots/2026-11-28-gameplay-clip.mp4)

**Gameplay recording, 2026-11-28 (62 s, 1920x1080, 14 MB):** [download the clip](https://github.com/jancaticgamer3212/shadps4-gtav-devbuild/raw/main/screenshots/2026-11-28-gameplay-clip.mp4) — on foot in Strawberry at ~16 FPS, blocky artifacts around 0:20, 30 FPS on the pause menu. Still below the 30+ FPS target, and soft because the window is below the guest's 1080p (problem 4).

---

## Problems found, and the fixes in this patch set

| # | Symptom | Root cause | Fix | Origin |
|---|---------|-----------|-----|--------|
| 1 | Crash / garbage geometry after inline GPU buffer writes | The **CE** path (`ProcessCeUpdate`) handled `PM4ItOpcode::WriteData` with a raw `memcpy` but never flushed pending texture downloads first (the DE path already called `Rasterizer::OnFence()`). Guest-written constants could land while a download was still in flight. | Call `rasterizer->OnFence()` before the memcpy in the CE `WriteData` case. | local |
| 2 | `vk_scheduler.cpp:245 SubmitExecution: Assertion Failed! Device lost during submit` — reproducible while driving | One Vulkan submit could hold thousands of draws (a whole driving frame). Windows' default **2 s TDR timeout** resets the display driver (`Display` Event 4101 + `nvlddmkm` Event 153), the device is lost and the assert fires. | Submit every *N* draws: new `submitDrawInterval` GPU setting + `Rasterizer::FlushPeriodically()` before every Draw/Dispatch (default 256, 0 = off). Also: skip `PopPendingOperations` entirely when the queue is empty (atomic fast path) and batch texture-download waits (wait once per flush instead of per image). | backport of upstream #5572, #5591, #5571 |
| 3 | `memory.cpp:1622 CarvePhysArea: Assertion Failed! Mapping cannot fit inside free region: size = 0x80000` after ~20 min of streaming, from `sceKernelMtypeprotect` | Guest `dmem` map fragmentation: a VMA's cached physical area can span several physical areas, so a single `CarvePhysArea` no longer fits. | Carve fragmented physical ranges slice-by-slice in `SetDirectMemoryType`, `PoolDecommit`, `UnmapBytesFromEntry`, `Free`; report whole contiguous runs in `DirectMemoryQuery` / `GetDirectMemoryType`. | backport of upstream #5495 (`851c9ff`) |
| 4 | Whole image soft/blurry: world, HUD and minimap, while the host FPS counter is crisp | The game always allocates a **1920x1080** scanout buffer; the emulator was outputting 1280x720, so every frame was downscaled 1.5x by the bilinear post-process pass. | Run the output at 1920x1080 (1:1). Any window smaller than 1080p on a 1080p panel re-introduces the downscale. FSR does not help here — it is skipped when input ≥ output, and EASU+RCAS at 1080p output costs ~10 ms on a P520. | config |
| 5 | Startup abort: `address_space.cpp:204 Insufficient system resources exist to complete the requested service` | `CreateFileMapping2` with `SEC_COMMIT` for an **8.25 GB** guest-memory backing (7936 MB + 512 MB) must fit the Windows commit limit. On a 16 GB machine with a 4 GB pagefile the limit is ~20.3 GB, so the game only starts when commit headroom is available. | Not a code bug — free memory (close background apps) or enlarge the pagefile. Documented here because it looks like a crash. | config |
| 6 | `Too many open files` / stdio handle exhaustion at boot | Windows CRT default stdio limit (512). | `_setmaxstdio(8192)` on Windows. | local |
| 7 | `--mount` was only honoured when passed on the command line, so GUI launches could not see the game folder | Nothing persisted the mount list. | `mounts.txt` in the user directory: one `source -> destination` per line, loaded when no `--mount` is given. | local |
| 8 | Boot-stopping log noise and `Log.sync` stalls from stub spam | `sceNpPartyCheckCallback`, `sceSslGetMemoryPoolStats`, `sceHttpGetMemoryPoolStats` logged at ERROR on every call. | Demote to TRACE/DEBUG and return a zeroed `OrbisHttpMemoryPoolStats`. | local |
| 9 | Missing `sceRazorCpu` marker symbols when the game resolves them through `libScePerf` | Only `libSceRazorCpu` exports were registered. | Register the three markers under the `libScePerf` library name as well. | local |
| 10 | `Internal resolution` setting in the GUI has no effect on this title | The game ignores `sceVideoOutGetResolutionStatus` for its render targets and always registers 1080p buffers. | Documented; set it to 1920x1080 for consistency only. | note |
| 11 | Crash with `null_gpu = true` | The title does not support the null-GPU path (access violation in `Subrender`). | Leave `null_gpu` disabled. | note |
| 12 | Per-thread CPU profiling impossible | Windows `GetThreadDescription` returns `E_NOTIMPL` on this emulator build. | Recorded for reference; FPS work was profiled with per-process CPU deltas instead. | note |

---

## Checklist

Status as of 2026-11-28.

- [x] Boots past the splash into in-world (1920x1080, 1:1)
- [x] CPU-path `WriteData` flush (fix 1)
- [x] Submit chunking + pending-op polling + batched download waits (fix 2)
- [x] Fragmented physical-mapping fix applied (no `CarvePhysArea` recurrence since; long-session soak still pending)
- [x] Sharp 1080p output (fix 4)
- [x] `mounts.txt` persistent mounts, `_setmaxstdio`, log-noise, `libScePerf` markers (fixes 6–9)
- [x] Rebuilds cleanly from this patch on top of `v.0.21.0` (clang-cl + Ninja)
- [x] Controller And Keyboard Support
- [x] Linux x86-64 build — boots under lavapipe to shader compilation / 3×1080p VideoOut buffers; in-game check on a real GPU still pending
- [x] No-argument start opens the built-in Big Picture GUI (Windows + Linux); the dev build itself still launches via `run-gta5.cmd`/`-g`
- [ ] **~20+ minute session without interruption** — the 1080p run hit the TDR reset after a few minutes of play
- [ ] **Driving session without `Device lost during submit`** — still reproducible; blocked on the Windows TDR timeout, see below
- [ ] TdrDelay/TdrDdiDelay registry change applied and soak-tested (needs admin + reboot)
- [ ] 30 FPS or better — single emulation thread is the bottleneck at ~17–22 FPS on the test machine
- [ ] Audio, trophies, save data and network features not systematically tested

### The remaining device-lost issue (TDR)

The submit chunking lowers the size of individual GPU submissions but does not change the driver's 2 s watchdog. On the test machine the crash was still reproducible while driving, together with:

```
System event: Display      4101  Display driver nvlddmkm stopped responding and has successfully recovered.
System event: nvlddmkm     153
```

Raise the timeout from an **elevated** command prompt, then reboot:

```bat
reg add "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" /v TdrDelay    /t REG_DWORD /d 20 /f
reg add "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" /v TdrDdiDelay /t REG_DWORD /d 20 /f
```

This makes long submits legal instead of fatal. It does not make them fast, and a genuinely wedged GPU will still reset after 20 s.

---

## Applying the patches

```bash
git clone --recursive https://github.com/shadps4-emu/shadPS4.git
cd shadPS4
git checkout v.0.21.0
git submodule update --init --recursive
git apply /path/to/patches/gtav-devbuild-fixes.patch
```

The complete text of every modified file is also in `sources/` for review.

## Building (Windows)

Prerequisites: Visual Studio 2022 Build Tools with the LLVM (clang-cl) component, CMake, Ninja. Then:

```bat
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
cmake -G Ninja -B build -S . -DCMAKE_BUILD_TYPE=Release ^
      -DCMAKE_C_COMPILER=clang-cl -DCMAKE_CXX_COMPILER=clang-cl
cmake --build build
```

or run `build.bat` (it locates `clang-cl` from the VS Build Tools install).

## Building (Linux)

Tested on Ubuntu 24.04 with clang 19, mold and GCC 14's libstdc++ (`std::ranges::to` needs 14.2). All third-party deps (SDL3, ffmpeg, glslang, protobuf, imgui, OpenAL, zlib-ng, libpng) are fetched and built by CMake; only libc, libstdc++, libudev and libuuid stay dynamic.

```bash
sudo apt install build-essential cmake ninja-build clang-19 lld-19 mold nasm \
    pkg-config git wget unzip g++-14 libstdc++-14-dev \
    libudev-dev libuuid1 uuid-dev libvulkan-dev \
    libx11-dev libxext-dev libxrandr-dev libxfixes-dev libxrender-dev \
    libxinerama-dev libxcursor-dev libxi-dev libxss-dev libxtst-dev \
    libxkbcommon-dev libxkbcommon-x11-dev libwayland-dev wayland-protocols \
    libdrm-dev libdecor-0-dev libglfw3-dev libopenal-dev libasound2-dev libpulse-dev

# git checkout with LF endings: upstream libpng's awk scripts break on CRLF
cmake -G Ninja -B build -S . -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_C_COMPILER=clang-19 -DCMAKE_CXX_COMPILER=clang++-19 \
      -DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=mold -DCMAKE_SHARED_LINKER_FLAGS=-fuse-ld=mold \
      -DCMAKE_CXX_SCAN_FOR_MODULES=OFF
cmake --build build --parallel $(nproc)
```

The build uses `-march=x86-64-v3`, so the binary needs an AVX2 CPU.

## Running (Linux)

The release tarball extracts to `shadps4-linux-x64/` containing `shadps4`, `run-gta5.sh`, `setup-mounts.sh` and a portable `user/` folder — config, logs and saves stay inside `user/`, nothing is written to `~/.local/share`.

```bash
./setup-mounts.sh /path/to/folder-containing-gta5   # writes user/mounts.txt
./run-gta5.sh                                       # reads it back and launches
```

Run `./shadps4` with no arguments for the normal GUI. The mount destination is still always `/host/x:`; only the host side in `user/mounts.txt` changes per machine (same rule as Windows, no drive letters involved). These scripts are in `linux/` in this repo too.

Headless validation done for this port (WSL2 + lavapipe, no GPU): mounts resolve, ELF loads, 318 shaders compile, three 1920x1080 VideoOut buffers register, ~41 s of playtime — then the game's own RAGE Hang Detect thread trips because software Vulkan runs at a few FPS. In-game rendering has to be judged on a real GPU.

## Running

```bat
shadPS4.exe --game "<path>\game_orbis_release.elf"
```

Starting `shadPS4.exe` with no arguments (double-click) opens the built-in Big Picture GUI (game list, Settings, Exit). That list only indexes proper PS4 folder dumps (needs `eboot.bin`/`param.sfo`), so the GTA V dev build does not appear in it — start the game with `run-gta5.cmd`, `-g`, or `--game`. `shadPS4.exe -b` forces the GUI, `shadPS4.exe --help` lists everything.
## Running (bankrelease)

```bat
shadPS4.exe --game "<path>\game_orbis_bankrelease.elf"
```


or put the mapping in `%APPDATA%\shadPS4\mounts.txt` and launch from the GUI:

```
X:/ -> /host/x:
```

### On another PC

The mount table is per machine. On a second laptop the ELF boots but every asset open under `/host/x:/...` fails — the first fatal one is `ps4\audio\audio_rel.rpf`, and the boot dies with `0xc0000005` (the "audio error"). That means the dev tree is there but not mapped, or the drive letter changed.

Run, with the folder that contains `gta5\build\dev_ng` (whatever its drive letter is on that PC):

```bat
setup-mounts.cmd "D:\"

Double-clicking `setup-mounts.cmd` asks for just the drive letter (e.g. `X` or `x`); passing a letter (`setup-mounts.cmd X`) or a folder works too.
```

It validates the tree, writes `%APPDATA%\shadPS4\mounts.txt` as `<root>/ -> /host/x:` (backing up any existing file), and prints the launch command.

The destination is always `/host/x:` — the drive letter in the game's paths is fixed inside the ELF. If you pass `--mount` by hand it must be `--mount "D:/" "/host/x:"`; `"/host/d:"` will not satisfy the game and the boot still dies at `audio_rel.rpf`.

## Installing into the Qt launcher

The Qt launcher only starts binaries registered under `%APPDATA%\shadPS4QtLauncher\versions`, so the release exe is not enough on its own. If you play through **shadPS4QtLauncher**:

1. Install **v.0.21.0** once via the launcher's Version Manager.
2. Put `shadPS4.exe` (from the release), `install-launcher.cmd` and `install-launcher.ps1` in one folder.
3. Run `install-launcher.cmd`. It reads `versions.json`, backs the stock exe up as `shadPS4.exe.stock-backup`, and copies the patched exe over the v.0.21.0 path.
4. Roll back to stock with `install-launcher.cmd -Restore`.

Close the launcher first if the copy fails with a file-in-use error. Both scripts are also attached to this release.

## Recommended settings

`%APPDATA%\shadPS4\config.json`, `GPU` section (fields used on the test machine):

```json
{
  "internal_screen_width": 1920,
  "internal_screen_height": 1080,
  "window_width": 1920,
  "window_height": 1080,
  "full_screen": true,
  "full_screen_mode": "Windowed",
  "fsr_enabled": false,
  "rcas_enabled": false,
  "present_mode": "Mailbox",
  "vblank_frequency": 60,
  "submit_draw_interval": 256,
  "pipeline_cache_enabled": true,
  "null_gpu": false
}
```

`full_screen_mode: "Windowed"` with `full_screen: true` is borderless 1920x1080. A real window must be smaller than the panel and will downscale the 1080p frame (softness).

## Known limitations

- **TDR while driving** — see checklist; requires the registry change above on this class of GPU.
- **~17–22 FPS** — one emulation thread is CPU-bound; lowering resolution does not help (the game renders 1080p regardless and the GPU is not saturated).
- **Cinematic/idle camera looks soft** — the game's own depth-of-field/motion blur, not emulator scaling.
- **FSR** — too expensive for this GPU; disable it.
- **Startup can fail on low-commit systems** — see problem 5.

---

## License and credits

The patch set and modified files are distributed under **GPL-2.0-or-later**, same as shadPS4 (see `LICENSE`). The prebuilt binary in Releases is built from upstream `v.0.21.0` plus `patches/gtav-devbuild-fixes.patch`; the corresponding complete source is the public upstream repository at that tag with this patch applied.

Backported upstream fixes: #5571, #5572, #5591, #5495. Everything else is local work for this dev build.

This project ships no game content. Emulator development is legal and GTA V PS4 dev-build research is preservation work; you are responsible for how you obtained and use the build.
