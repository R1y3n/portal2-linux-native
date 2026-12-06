# Portal 2 Linux Build Procedure

> **Prerequisites:** Read `TOOLCHAIN.md` first — gcc 4.6.3 must be extracted and on `PATH`/`LD_LIBRARY_PATH`.
> **Working directory:** `$SRCROOT = /home/hp/proj/git/portal2-linux/portal2_src-main/portal2_src-main`

---

## Step 1 — Set the Environment

```bash
export SRCROOT=/home/hp/proj/git/portal2-linux/portal2_src-main/portal2_src-main
export CC=/home/hp/gcc-4.6/usr/bin/gcc-4.6
export CXX=/home/hp/gcc-4.6/usr/bin/g++-4.6
export AR=/home/hp/gcc-4.6/usr/bin/ar
export PATH=/home/hp/gcc-4.6/usr/bin:$PATH
export LD_LIBRARY_PATH=/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu:\
/home/hp/gcc-4.6/usr/lib:/home/hp/gcc-4.6/usr/lib32:$LD_LIBRARY_PATH
cd "$SRCROOT"
```

---

## Step 2 — Generate Makefiles

The custom `vpc2mak.pl` scans `.vpc` project files and generates one GNU Makefile per project directory plus a master `Makefile`.

```bash
CFG=release perl devtools/bin/vpc2mak.pl
```

Output:
- `194` `<project>.mak` files, one per source directory.
- `SRCROOT/Makefile` — master makefile that recurses into all project directories.

To generate for a single project only:

```bash
CFG=release perl devtools/bin/vpc2mak.pl tier0/tier0.vpc
```

---

## Step 3 — Build Base Libraries (in order)

Base libraries must be built before game DLLs and executables.

```bash
# tier0
rm -rf tier0/obj
CFG=release make -C tier0 -f tier0.mak -j4 all

# tier1 (depends on tier0)
rm -rf tier1/obj
CFG=release make -C tier1 -f tier1.mak -j4 all

# tier2
rm -rf tier2/obj
CFG=release make -C tier2 -f tier2.mak -j4 all

# tier3
rm -rf tier3/obj
CFG=release make -C tier3 -f tier3.mak -j4 all

# vstdlib
rm -rf vstdlib/obj
CFG=release make -C vstdlib -f vstdlib.mak -j4 all

# mathlib
rm -rf mathlib/obj
CFG=release make -C mathlib -f mathlib.mak -j4 all
```

All six produce `lib/linux/<name>_486.a`.

**Verified built base libraries:**

| Library | Output | Status |
|---|---|---|
| `tier0` | `lib/linux/tier0_486.a` | ✓ Built |
| `tier1` | `lib/linux/tier1_486.a` | ✓ Built |
| `tier2` | `lib/linux/tier2_486.a` | ✓ Built |
| `tier3` | `lib/linux/tier3_486.a` | ✓ Built |
| `vstdlib` | `lib/linux/vstdlib_486.a` | ✓ Built |
| `mathlib` | `lib/linux/mathlib_486.a` | ✓ Built |

---

## Step 4 — Build Game DLLs and Executables

After base libraries, build the game components:

```bash
# Portal 2 game server DLL
rm -rf game/server/obj
CFG=release make -C game/server -f server_portal2.mak -j4 all
# Output: linux/server_i486.so

# Portal 2 game client DLL
rm -rf game/client/obj
CFG=release make -C game/client -f client_portal2.mak -j4 all
# Output: linux/client_i486.so

# Portal 2 client executable
rm -rf launcher_main/obj
CFG=release make -C launcher_main -f launcher_main.mak -j4 all
# Output: linux/portal2_linux

# Dedicated server DLL
rm -rf dedicated/obj
CFG=release make -C dedicated -f dedicated.mak -j4 all
# Output: linux/dedicated_i486.so
```

> ⚠️ Game DLLs and the launcher have not been fully built yet — they may encounter additional source compatibility issues beyond those fixed for the base libraries (see `SOURCE_COMPAT.md`).

---

## Step 5 — Clean / Rebuild

```bash
# Clean a single project
make -C tier0 -f tier0.mak clean

# Full clean of all generated output
rm -rf linux/ obj/ lib/linux/*.a   # (careful: removes prebuilt symlink targets? No — lib/linux is a symlink)
```

To regenerate all makefiles from scratch:

```bash
find . -name '*.mak' -delete
rm -f Makefile
CFG=release perl devtools/bin/vpc2mak.pl
```

---

## Debug / Verbose Build

```bash
# Verbose make output
CFG=release make -C tier0 -f tier0.mak VERBOSE=1

# Debug output from vpc2mak.pl
CFG=release VERBOSE=1 perl devtools/bin/vpc2mak.pl tier0/tier0.vpc
```

---

## Output Locations

| Artifact | Path |
|---|---|
| Static libraries | `$SRCROOT/lib/linux/*_486.a` |
| Shared libraries (game DLLs) | `$SRCROOT/linux/*_i486.so` |
| Executables | `$SRCROOT/linux/<name>` (e.g. `portal2_linux`) |
| Object files | `<project>/obj/*.o` |
| Master makefile | `$SRCROOT/Makefile` |

---
