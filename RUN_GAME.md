# Portal 2 Linux Project Structure & Runtime

> This document covers the repository layout, the prebuilt library symlink, output locations,
> and how to launch the game (⚠️ game assets are **not** included in this repository — see below).

---

## Repository Layout

```
/home/hp/proj/git/portal2-linux/
├── BUILD_SYSTEM.md            # This project's build system overview
├── TOOLCHAIN.md               # gcc 4.6.3 extraction & configuration
├── BUILD_PROCEDURE.md         # Step-by-step build commands
├── SOURCE_COMPAT.md           # Source compatibility fixes & shims
├── RUN_GAME.md                # How to launch the game (this file)
├── gcc/gcc/                   # gcc 4.6.3 Ubuntu .deb packages
│   ├── gcc-4.6_4.6.3-1ubuntu5_amd64.deb
│   ├── g++-4.6_4.6.3-1ubuntu5_amd64.deb
│   └── ... (20+ packages)
├── Portal.2.Libraries/
│   └── lib/linux/             # Prebuilt 32-bit Valve static libs + shared libs
│       ├── tier0_486.a, tier1_486.a, tier2_486.a, tier3_486.a
│       ├── vstdlib_486.a, mathlib_486.a
│       ├── steamclient_i486.so, steam_api_i486.so, tier0_s_i486.so
│       └── system/            # crt1.o, libc.so.6, ld-linux.so.2, libstdc++.a, libgcc.a
└── portal2_src-main/
    └── portal2_src-main/      # $SRCROOT — Source engine source tree
        ├── devtools/
        │   ├── bin/vpc2mak.pl         # Custom .vpc → Makefile generator (created)
        │   ├── bin/linux/vpc          # Prebuilt 32-bit Valve Project Creator ELF
        │   ├── bin/linux/ccache
        │   ├── makefile_base_linux.mak # Custom Linux base makefile (created)
        │   ├── makefile_base_posix.mak # Stock base flags
        │   ├── gendbg.sh
        │   └── version_script.linux.txt
        ├── vpc_scripts/             # .vpc base settings
        ├── external/vpc/utils/vpc/  # VPC tool C++ source
        ├── build-compat/            # Source compat shims (created)
        │   ├── new.h                  # <new.h> -> <new>
        │   └── sys/sysctl.h         # Stub for BSD-only header
        ├── lib/linux -> ...         # Symlink to Portal.2.Libraries/lib/linux (created)
        ├── game/server/server_portal2.vpc
        ├── game/client/client_portal2.vpc
        ├── launcher_main/launcher_main.vpc
        ├── dedicated_main/dedicated_main.vpc
        ├── dedicated/dedicated.vpc
        ├── engine/engine.vpc
        ├── tier0/tier0.vpc (and tier1, tier2, tier3, vstdlib, mathlib)
        └── 194+ .vpc project files
```

---

## Key Artifacts Created

| Artifact | Path | Purpose |
|---|---|---|
| Toolchain | `/home/hp/gcc-4.6/usr/bin/gcc-4.6`, `g++-4.6` | Extracted gcc 4.6.3, isolated from system |
| Base makefile | `devtools/makefile_base_linux.mak` | Linux-only compiler/linker flags (`-m32`, gcc 4.6) |
| Makefile generator | `devtools/bin/vpc2mak.pl` | Parses `.vpc` → emits GNU makefiles (194 generated) |
| Lib symlink | `portal2_src-main/lib/linux` → `Portal.2.Libraries/lib/linux` | Makes prebuilt `.a`/`.so` visible to generated makefiles |
| Shim: new.h | `build-compat/new.h` | `#include <new.h>` → `<new>` |
| Shim: sysctl.h | `build-compat/sys/sysctl.h` | Stub for BSD-only header on Linux |

---

## Build Outputs

After a successful build, artifacts land in:

```
$SRCROOT/lib/linux/          # Static libraries: tier0_486.a, tier1_486.a, ...
$SRCROOT/linux/              # Shared libs + executables:
    server_i486.so           # Portal 2 game server DLL
    client_i486.so           # Portal 2 game client DLL
    portal2_linux            # Portal 2 client executable
    dedicated_i486.so        # Dedicated server DLL
```

---

## ⚠️ Game Assets Are NOT Included

This repository contains **only source code and build infrastructure**. It does **not** contain:

- Portal 2 game content (`portal2/` maps, models, materials, sounds)
- `game/bin/` directory
- Steam client libraries / `steam_api.dll` equivalents beyond what's in `Portal.2.Libraries/`
- Game executable configuration files

To actually **run** Portal 2, you need a complete Portal 2 game installation (the retail game files) to provide:
- `game/portal2/` content directory
- `game/bin/` launch scripts / configuration
- Game assets (maps, models, textures, sounds)

---

## How to Launch the Game (Once Assets Exist)

Assuming a full Portal 2 game installation is placed under `$SRCROOT/game/`, the launch command would be:

### Client (single-player / multiplayer)

```bash
cd "$SRCROOT/game"
./bin/portal2_linux
```

Or if the executable is placed directly in `$SRCROOT/linux/`:

```bash
cd "$SRCROOT"
./linux/portal2_linux -game portal2
```

### Dedicated Server

```bash
cd "$SRCROOT/game"
./bin/srcds_linux -game portal2 +map <mapname>
```

Or using the dedicated server DLL:

```bash
cd "$SRCROOT"
./linux/dedicated_i486.so -game portal2
```

### Typical Launch Options

| Option | Purpose |
|---|---|
| `-game portal2` | Mount the Portal 2 game content |
| `-console` | Enable developer console |
| `-novid` | Skip intro video |
| `-windowed -w 1280 -h 720` | Windowed mode at resolution |
| `-steam` | Initialize SteamAPI |
| `+map <name>` | Load a specific map (dedicated server) |

### Required Runtime Libraries (32-bit)

On a modern 64-bit Linux host, you need 32-bit compatibility packages:

```bash
# Debian/Ubuntu example
sudo apt-get install lib32stdc++6 lib32gcc-s1 lib32z1 lib32ncurses5
```

Plus the prebuilt Valve shared libraries from `Portal.2.Libraries/lib/linux/`:
- `steamclient_i486.so`
- `steam_api_i486.so`
- `tier0_s_i486.so`

These must be findable at runtime (via `LD_LIBRARY_PATH` or placed next to the executable).

---

## Current Status

| Component | Status |
|---|---|
| Build system (vpc2mak.pl + makefile_base_linux.mak) | ✓ Working |
| gcc 4.6.3 toolchain | ✓ Extracted & verified |
| Base libraries (tier0–tier3, vstdlib, mathlib) | ✓ All 6 built |
| Game server DLL (`server_i486.so`) | ⚠️ Makefile generated; not yet built |
| Game client DLL (`client_i486.so`) | ⚠️ Makefile generated; not yet built |
| Client executable (`portal2_linux`) | ⚠️ Makefile generated; not yet built |
| Dedicated server (`dedicated_i486.so`) | ⚠️ Makefile generated; not yet built |
| Game assets | ✗ Not included |
| Working `./portal2_linux` launch | ✗ Needs assets + game DLLs built |

---
