# Portal 2 Linux Native Build System

> **Repository:** `/home/hp/proj/git/portal2-linux/`
> **Source tree:** `portal2_src-main/portal2_src-main/` (referred to as `$SRCROOT`)
> **Prebuilt libraries:** `Portal.2.Libraries/lib/linux/`
> **Toolchain:** gcc 4.6.3 (extracted standalone to `/home/hp/gcc-4.6/`)

---

## Repository Layout

```
/home/hp/proj/git/portal2-linux/
├── gcc/gcc/                          # gcc 4.6.3 Ubuntu .deb packages (extracted to /home/hp/gcc-4.6/)
├── Portal.2.Libraries/
│   └── lib/linux/                    # Prebuilt 32-bit (i486) Valve static libs + shared libs
│       ├── tier0_486.a, tier1_486.a, tier2_486.a, tier3_486.a
│       ├── vstdlib_486.a, mathlib_486.a
│       ├── steamclient_i486.so, steam_api_i486.so, tier0_s_i486.so
│       └── system/                   # crt1.o, libc.so.6, ld-linux.so.2, etc.
└── portal2_src-main/
    └── portal2_src-main/             # $SRCROOT — Source engine source tree
        ├── devtools/
        │   ├── bin/
        │   │   ├── vpc2mak.pl        # Custom .vpc → GNU Makefile generator (created)
        │   │   ├── linux/
        │   │   │   ├── vpc           # Prebuilt 32-bit Valve Project Creator ELF
        │   │   │   └── ccache
        │   │   └── vpc2linuxmake.pl  # Stock (incomplete) Linux makefile generator
        │   ├── makefile_base_posix.mak  # Stock base flags (Linux + OSX)
        │   ├── makefile_base_linux.mak  # Custom Linux-only base makefile (created)
        │   ├── gendbg.sh
        │   └── version_script.linux.txt
        ├── vpc_scripts/              # .vpc base settings (source_posix_base.vpc, etc.)
        ├── external/vpc/utils/vpc/   # VPC tool C++ source + Makefile
        ├── build-compat/             # Source compatibility shims (created)
        │   ├── new.h                 # <new.h> -> <new> shim
        │   └── sys/sysctl.h          # Stub for BSD-only header
        ├── lib/linux -> ...          # Symlink to Portal.2.Libraries/lib/linux (created)
        ├── game/server/server_portal2.vpc
        ├── game/client/client_portal2.vpc
        ├── launcher_main/launcher_main.vpc
        ├── dedicated_main/dedicated_main.vpc
        ├── dedicated/dedicated.vpc
        ├── engine/engine.vpc
        ├── tier0/tier0.vpc, tier1/, tier2/, tier3/, vstdlib/, mathlib/
        └── 194+ .vpc project files total
```

---

## Build Pipeline (How It Works)

The original Valve build flow is:

```
.vpc project files
      │
      ▼
VPC (Valve Project Creator)  →  generates .vcproj / Makefiles
      │
      ▼
GNU make                     →  compiles .cpp → .o
      │
      ▼
ar / ld                      →  static libs (.a) + shared libs (.so)
      │
      ▼
$SRCROOT/linux/              # Output: server_i486.so, client_i486.so, portal2_linux
```

**Problem:** The stock `vpc2linuxmake.pl` cannot generate Linux makefiles for this tree because:
- Zero `.vpc` files contain `$linux` / `buildforlinux` markers (the script only emits makefiles for Linux-annotated projects).
- It skips `.inc` include files where the real source lists live.
- It does not handle `[$LINUX]` / `[$POSIX]` conditional compilation blocks.

**Solution:** A custom generator `devtools/bin/vpc2mak.pl` was written that:
- Parses `.vpc` + `.inc` chains with macro substitution and `$include` resolution.
- Evaluates `[$LINUX]`/`[$POSIX]` as true, `[$WIN32]`/`[$X360]`/`[$PS3]` as false.
- Excludes platform-incompatible sources (xbox, ps3, dx9sdk, bink).
- Emits one `.mak` per project directory + a master `Makefile` in `$SRCROOT`.

---

## Generated Makefile Structure

Each generated `<project>.mak` contains:

```make
NAME=tier0
SRCROOT=/home/hp/.../portal2_src-main
PROJDIR=/home/hp/.../tier0
CONFTYPE=lib
CFG=release
CPPFILES= \  (absolute paths to .cpp files)
CFILES= \    (absolute paths to .c files)
LIBFILES= \  (resolved .a / .so paths from lib/linux/)
INCLUDEDIRS= (standard Source include roots + build-compat)
OUTPUTFILE=/home/hp/.../lib/linux/tier0_486.a

OBJ_DIR = obj
OBJS = $(addprefix $(OBJ_DIR)/, $(notdir $(CPPFILES:.cpp=.o) $(CFILES:.c=.o)))

include $(SRCROOT)/devtools/makefile_base_linux.mak

$(OBJ_DIR)/file.o : /path/to/file.cpp
	$(DO_CC)
```

`makefile_base_linux.mak` provides:
- Compiler/linker flags for 32-bit (`-m32`, `-march=pentium4`, `-msse2 -mfpmath=sse`)
- `DO_CC` compile rule helper
- `ar crs` archiving via `ARFLAGS=crs`
- Shared library linking via `-shared ... -Wl,--no-undefined`
- Executable linking

---

## Build Targets (Linux)

| Project (.vpc) | Output | Type |
|---|---|---|
| `tier0/tier0.vpc` | `lib/linux/tier0_486.a` | static lib |
| `tier1/tier1.vpc` | `lib/linux/tier1_486.a` | static lib |
| `tier2/tier2.vpc` | `lib/linux/tier2_486.a` | static lib |
| `tier3/tier3.vpc` | `lib/linux/tier3_486.a` | static lib |
| `vstdlib/vstdlib.vpc` | `lib/linux/vstdlib_486.a` | static lib |
| `mathlib/mathlib.vpc` | `lib/linux/mathlib_486.a` | static lib |
| `game/server/server_portal2.vpc` | `linux/server_i486.so` | game server DLL |
| `game/client/client_portal2.vpc` | `linux/client_i486.so` | game client DLL |
| `launcher_main/launcher_main.vpc` | `linux/portal2_linux` | client executable |
| `dedicated_main/dedicated_main.vpc` | `linux/<dedicated>` | dedicated server executable |
| `dedicated/dedicated.vpc` | `linux/dedicated_i486.so` | dedicated server DLL |

**Build order:** base libs (tier0 → tier1 → tier2 → tier3 → vstdlib → mathlib) before game DLLs, then executables.

---

## Files Created / Modified

### New files
- `devtools/makefile_base_linux.mak` — Linux-only base makefile (gcc 4.6, `-m32`, native toolchain)
- `devtools/bin/vpc2mak.pl` — Custom `.vpc` → GNU Makefile generator
- `build-compat/new.h` — `<new.h>` → `<new>` compatibility shim
- `build-compat/sys/sysctl.h` — Stub header for Linux (BSD `sysctl()` guarded by `#ifdef OSX`)
- `lib/linux` → symlink to `Portal.2.Libraries/lib/linux/`

### Modified files
- None in the source tree (all additions are new files)

---
