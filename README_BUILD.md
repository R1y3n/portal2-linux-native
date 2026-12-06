# Portal 2 — Native Linux Build Documentation

> Repository: `/home/hp/proj/git/portal2-linux/`
> Source tree: `portal2_src-main/portal2_src-main/` (`$SRCROOT`)
> Toolchain: gcc 4.6.3 (extracted standalone to `/home/hp/gcc-4.6/`)

---

## Documentation Index

| File | Contents |
|---|---|
| `BUILD_SYSTEM.md` | Build pipeline, repository layout, generated makefile structure, build targets |
| `TOOLCHAIN.md` | gcc 4.6.3 extraction, environment setup, required shared libraries |
| `BUILD_PROCEDURE.md` | Step-by-step build commands (generate → base libs → game DLLs → exe) |
| `SOURCE_COMPAT.md` | Source compatibility fixes, macros, shims, excluded platform sources |
| `RUN_GAME.md` | Project structure, output locations, launch command, runtime prerequisites |

---

## Quick Start

```bash
# 1. Environment
export SRCROOT=/home/hp/proj/git/portal2-linux/portal2_src-main/portal2_src-main
export CC=/home/hp/gcc-4.6/usr/bin/gcc-4.6
export CXX=/home/hp/gcc-4.6/usr/bin/g++-4.6
export AR=/home/hp/gcc-4.6/usr/bin/ar
export PATH=/home/hp/gcc-4.6/usr/bin:$PATH
export LD_LIBRARY_PATH=/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu:\
/home/hp/gcc-4.6/usr/lib:/home/hp/gcc-4.6/usr/lib32:$LD_LIBRARY_PATH

# 2. Generate all makefiles
cd "$SRCROOT"
CFG=release perl devtools/bin/vpc2mak.pl

# 3. Build base libraries (verified working)
for proj in tier0 tier1 tier2 tier3 vstdlib mathlib; do
  rm -rf "$proj/obj"
  CFG=release make -C "$proj" -f "$proj.mak" -j4 all
done

# 4. Build game DLLs and executable (not yet fully tested)
CFG=release make -C game/server -f server_portal2.mak -j4 all       # linux/server_i486.so
CFG=release make -C game/client -f client_portal2.mak -j4 all      # linux/client_i486.so
CFG=release make -C launcher_main -f launcher_main.mak -j4 all     # linux/portal2_linux
```

---

## What Was Built (Verified)

All six base static libraries compile and archive successfully with gcc 4.6.3:

```
lib/linux/tier0_486.a   (471 KB)
lib/linux/tier1_486.a   (1.4 MB)
lib/linux/tier2_486.a   (513 KB)
lib/linux/tier3_486.a   (125 KB)
lib/linux/vstdlib_486.a (931 KB)
lib/linux/mathlib_486.a (735 KB)
```

## What Remains

1. Build `game/server/server_portal2.vpc` → `linux/server_i486.so`
2. Build `game/client/client_portal2.vpc` → `linux/client_i486.so`
3. Build `launcher_main/launcher_main.vpc` → `linux/portal2_linux`
4. Obtain Portal 2 game assets (maps, models, `game/portal2/`, etc.)
5. Launch: `cd game && ./bin/portal2_linux`

---
