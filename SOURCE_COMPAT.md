# Portal 2 Linux Source Compatibility Notes

> The Source engine targets gcc 4.6.3 (2011–2012). Building on modern systems requires several
> source-level compatibility fixes. These were addressed via build flags and compatibility shims
> rather than editing source files where possible.

---

## Fixes Applied (via `makefile_base_linux.mak`)

### 1. Compiler platform defines

`public/tier0/platform.h` branches on `defined(COMPILER_GCC)`. Without it, the file falls into an
empty `#else` block and `DLL_*`, `FORCEINLINE`, `FMTFUNCTION`, etc. are never defined.

```make
DEFINES += -DVPROF_LEVEL=1 -DGNUC -D_LINUX -DLINUX -DPOSIX -D_POSIX -DCOMPILER_GCC
```

### 2. Windows declspec macros (undefined on Linux)

```make
DEFINES += -DFORCEINLINE= -DDLL_IMPORT= -DDLL_EXPORT= \
           -DDLL_CLASS_IMPORT= -DDLL_CLASS_EXPORT= -DDLL_DATA_IMPORT= -DDLL_DATA_EXPORT=
```

### 3. Symbol visibility

```make
SymbolVisibility ?= hidden
```

### 4. ar flags separation

The stock makefile had `AR = ar crs` (binary + flags combined). When `AR` is overridden from the
environment (to point at gcc 4.6's `ar`), the `crs` flags are lost. Split them:

```make
AR = ar
ARFLAGS ?= crs
```

### 5. `ar` does not need `LIBFILES` for static libs

Static library archiving (`ar crs lib.a obj/*.o`) only needs object files. The generated
`.mak` previously passed unresolved `LIBFILES` (`.lib` references that don't exist on Linux) to
`ar`, causing failures. Fixed to archive only `$(OBJS)`.

---

## Compatibility Shims (in `build-compat/`)

### `build-compat/new.h`

```c
#ifndef _PORTAL2_COMPAT_NEW_H_
#define _PORTAL2_COMPAT_NEW_H_
#include <new>
#endif
```

**Why:** `public/tier0/platform.h` includes `<new.h>`, which was removed from gcc's standard
library headers long before gcc 4.6. Adding `build-compat/` to `INCLUDEDIRS` lets
`#include <new.h>` resolve to this shim, which includes `<new>`.

### `build-compat/sys/sysctl.h`

```c
#ifndef _SYS_SYSCTL_H_STUB
#define _SYS_SYSCTL_H_STUB
#endif
```

**Why:** `tier0/cpu_posix.cpp` unconditionally includes `<sys/sysctl.h>`, which is BSD-only and
does not exist on Linux. The actual `sysctl()` call is guarded by `#ifdef OSX` (Linux uses
`/proc/cpuinfo` instead), so the header is only needed to satisfy the preprocessor. This stub
makes the include succeed.

`build-compat/` is added to `INCLUDEDIRS` in every generated `.mak`.

---

## Excluded Platform-Specific Sources (in `vpc2mak.pl`)

The original `vpc2linuxmake.pl` hardcodes Linux exclusions; `vpc2mak.pl` replicates them:

```perl
next if ($rest =~ /dx9sdk/i);
next if ($rest =~ /_360/i);
next if ($rest =~ /xbox_console\.cpp/i);
next if ($rest =~ /xbox_system\.cpp/i);
next if ($rest =~ /xbox_win32stubs\.cpp/i);
next if ($rest =~ /binkw32/i || $rest =~ /binkxenon/i);
next if ($rest =~ /ps3_console\.cpp/i);
next if ($rest =~ /prxexport\.cpp/i);
```

These are Xbox 360, PS3, DirectX 9, and Bink Video sources that have no Linux equivalent.

---

## Remaining Known Issues (for game DLLs / launcher / engine)

The base libraries (`tier0`–`tier3`, `vstdlib`, `mathlib`) build cleanly. Higher-level targets
(`game/server`, `game/client`, `launcher_main`, `engine`) may still encounter:

| Issue | Likely fix |
|---|---|
| `DebuggerBreak` undeclared | Define as `__builtin_trap()` or `raise(SIGTRAP)` for Linux |
| `Warning` macro conflict | `dbg.h` defines `Warning(...)` as `((void)0)` in some configs |
| `CAutoLockT` copy-constructor (C++11 deleted) | `-fpermissive` already set; may need source guard |
| `m_threadId` not declared | Fixed by `-D_POSIX` (was missing underscore) |
| `sys/sysctl.h` missing | Fixed by `build-compat/sys/sysctl.h` stub |
| `<new.h>` missing | Fixed by `build-compat/new.h` shim |
| `-Wno-c++11-extensions` unrecognized by gcc 4.6 | Harmless warning; can be dropped for gcc 4.6 |

---
