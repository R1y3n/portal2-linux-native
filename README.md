# portal2-linux-native

Build the Portal 2 Source engine natively on Linux using the original Valve build pipeline (VPC → GNU Make → gcc 4.6.3).

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![gcc 4.6.3](https://img.shields.io/badge/toolchain-gcc%204.6.3-blue.svg)](TOOLCHAIN.md)
[![Platform: Linux](https://img.shields.io/badge/platform-linux-green.svg)](RUN_GAME.md)

---

## 📋 Table of Contents

- [About](#about)
- [What's Included vs What You Bring](#whats-included-vs-what-you-bring)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Build Procedure](#build-procedure)
- [Project Structure](#project-structure)
- [Source Compatibility](#source-compatibility)
- [Running the Game](#running-the-game)
- [License](#license)
- ⚠️ [Important Legal Notice](#important-legal-notice)

---

## About

This project provides the **build infrastructure** to compile the Portal 2 / Source engine natively on Linux (32-bit, i486). It reconstructs Valve's original Linux build pipeline:

```
.vpc project files  →  vpc2mak.pl  →  GNU Makefiles  →  gcc 4.6.3  →  .so / .a binaries
```

It includes:

- **`scripts/vpc2mak.pl`** — Custom `.vpc` → GNU Makefile generator (the stock `vpc2linuxmake.pl` cannot handle this tree)
- **`scripts/makefile_base_linux.mak`** — Linux-only base makefile (gcc 4.6, `-m32`, native toolchain)
- **`build-compat/` shims** — `new.h` → `<new>`, stub `sys/sysctl.h`, empty `DLL_*` macros, `FORCEINLINE`, `COMPILER_GCC`, `_POSIX`
- **Documentation** — Toolchain setup, build procedure, source compatibility, runtime instructions

**Verified working:** All six base static libraries (`tier0`, `tier1`, `tier2`, `tier3`, `vstdlib`, `mathlib`) compile and archive successfully.

---

## What's Included vs What You Bring

### ✅ Included in this repository

| Item | Location |
|---|---|
| Build scripts | `scripts/` |
| Documentation | `*.md` |
| License | `LICENSE` |
| `.gitignore` | `.gitignore` |

### ❌ You must supply yourself (bring your own)

| Item | Why |
|---|---|
| `portal2_src-main/` | Portal 2 Source engine source tree |
| `Portal.2.Libraries/` | Prebuilt 32-bit Valve static & shared libraries |
| `assets/` | Portal 2 game content (maps, models, sounds, etc.) |

These are **gitignored** and not tracked. Place them next to this repo (or inside it, per the build procedure) before building.

---

## Prerequisites

- **gcc 4.6.3** and **g++ 4.6.3** (exact version pinned by the repo)
- **binutils 2.22** (`ar`, `ld`, `as`)
- **32-bit multilib** support (`-m32`)
- GNU Make, Perl
- 32-bit runtime libraries: `lib32stdc++6`, `lib32gcc-s1`, `lib32z1`

A standalone gcc 4.6.3 toolchain can be extracted from the `.deb` packages in `gcc/gcc/` (no root required — see [TOOLCHAIN.md](TOOLCHAIN.md)).

---

## Quick Start

```bash
# Clone this repo
git clone <your-fork> portal2-linux-native
cd portal2-linux-native

# Place your source tree and libraries alongside:
#   Portal.2.Libraries/
#   portal2_src-main/portal2_src-main/   (the actual SRCROOT)
#   assets/

# Set up the gcc 4.6.3 toolchain
export SRCROOT=$PWD/portal2_src-main/portal2_src-main
export CC=/home/hp/gcc-4.6/usr/bin/gcc-4.6
export CXX=/home/hp/gcc-4.6/usr/bin/g++-4.6
export AR=/home/hp/gcc-4.6/usr/bin/ar
export PATH=/home/hp/gcc-4.6/usr/bin:$PATH
export LD_LIBRARY_PATH=/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu:\
/home/hp/gcc-4.6/usr/lib:/home/hp/gcc-4.6/usr/lib32:$LD_LIBRARY_PATH

# Generate makefiles
CFG=release perl scripts/vpc2mak.pl

# Build base libraries (verified working)
for proj in tier0 tier1 tier2 tier3 vstdlib mathlib; do
  rm -rf "$proj/obj"
  CFG=release make -C "$SRCROOT/$proj" -f "$SRCROOT/$proj/$proj.mak" -j4 all
done
```

---

## Build Procedure

See [BUILD_PROCEDURE.md](BUILD_PROCEDURE.md) for the complete step-by-step guide, including:

1. Environment setup
2. Makefile generation
3. Base library build order
4. Game DLL and executable builds
5. Clean / rebuild

See [BUILD_SYSTEM.md](BUILD_SYSTEM.md) for the build pipeline architecture.

See [SOURCE_COMPAT.md](SOURCE_COMPAT.md) for the source compatibility fixes applied.

---

## Project Structure

```
portal2-linux-native/
├── .gitignore              # Ignores user-provided source & build output
├── LICENSE                 # MIT License (build infrastructure only)
├── README.md               # This file
├── BUILD_SYSTEM.md         # Build pipeline architecture
├── TOOLCHAIN.md            # gcc 4.6.3 extraction & configuration
├── BUILD_PROCEDURE.md      # Step-by-step build commands
├── SOURCE_COMPAT.md        # Source compatibility fixes & shims
├── RUN_GAME.md             # Launch instructions & runtime prerequisites
├── scripts/
│   ├── vpc2mak.pl          # .vpc → GNU Makefile generator
│   └── makefile_base_linux.mak  # Linux base makefile
├── Portal.2.Libraries/     # 🚫 Gitignored — you provide
├── portal2_src-main/       # 🚫 Gitignored — you provide
└── assets/                 # 🚫 Gitignored — you provide
```

---

## Source Compatibility

The Source engine targets gcc 4.6.3 (2011–2012). Building with it requires several compatibility fixes, all applied via build flags and shims (no source editing required for base libraries):

- `COMPILER_GCC`, `_POSIX`, `FORCEINLINE`, `DLL_*` macros defined empty
- `build-compat/new.h` — `<new.h>` → `<new>` shim
- `build-compat/sys/sysctl.h` — BSD-only header stub for Linux

See [SOURCE_COMPAT.md](SOURCE_COMPAT.md) for details.

---

## Running the Game

See [RUN_GAME.md](RUN_GAME.md) for the launch command and runtime prerequisites.

**Short version** (once game assets and DLLs are built):

```bash
cd game
./bin/portal2_linux -game portal2 -novid -console
```

⚠️ Game assets are **not** included — you need a Portal 2 game installation.

---

## License

Build infrastructure, documentation, and scripts: [MIT License](LICENSE).

⚠️ **Legal Notice:** This repository does NOT include Valve's Source engine code, prebuilt libraries, or game assets. You must obtain your own copy of the Portal 2 source tree and libraries. Valve's Source engine code is copyright Valve Corporation. By using these build scripts, you affirm you have the right to compile and use the source code you provide.

---

## Contributing

1. Fork the repo
2. Add your source tree locally (gitignored)
3. Fix build issues for game DLLs / launcher / engine targets
4. Submit a pull request with improvements to scripts or documentation
