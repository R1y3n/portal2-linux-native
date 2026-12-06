# Portal 2 Linux Toolchain (gcc 4.6.3)

> The Source engine (Portal 2, ~2011–2012 main branch) was built against **gcc 4.6.3**.
> Modern gcc (14.x on this host) rejects 2011-era constructs (`<new.h>`, `DLL_*` declspec macros,
> deleted copy-constructors, `noexcept`, etc.). The repo itself pins `GCC_VER=-4.6` in
> `devtools/makefile_base_posix.mak`.

---

## Toolchain Location

Prebuilt Ubuntu 12.04 `.deb` packages are staged in:

```
/home/hp/proj/git/portal2-linux/gcc/gcc/
    ├── gcc-4.6_4.6.3-1ubuntu5_amd64.deb
    ├── g++-4.6_4.6.3-1ubuntu5_amd64.deb
    ├── g++-4.6-multilib_4.6.3-1ubuntu5_amd64.deb
    ├── gcc-4.6-multilib_4.6.3-1ubuntu5_amd64.deb
    ├── cpp-4.6_4.6.3-1ubuntu5_amd64.deb
    ├── binutils_2.22-6ubuntu1_amd64.deb
    ├── libgmp10_5.0.2+dfsg-2ubuntu1_amd64.deb
    ├── libmpfr4_3.1.0-3ubuntu2_amd64.deb
    ├── libmpc2_0.9-4_amd64.deb
    ├── libstdc++6-4.6-dev_4.6.3-1ubuntu5_amd64.deb
    ├── lib32gomp1_4.6.3-1ubuntu5_amd64.deb
    ├── lib32quadmath0_4.6.3-1ubuntu5_amd64.deb
    ├── libc6-dev-i386_2.15-0ubuntu10_amd64.deb
    ├── linux-libc-dev_3.2.0-23.36_amd64.deb
    └── ...
```

## Extraction (no root required)

```bash
mkdir -p /home/hp/gcc-4.6
cd /home/hp/proj/git/portal2-linux/gcc/gcc
for deb in *.deb; do
    dpkg-deb -x "$deb" /home/hp/gcc-4.6
done
```

`dpkg-deb -x` extracts files only (no maintainer scripts), so nothing touches the system libc or package manager.

## Verification

```bash
/home/hp/gcc-4.6/usr/bin/gcc-4.6 --version
# gcc (Ubuntu/Linaro 4.6.3-1ubuntu5) 4.6.3

/home/hp/gcc-4.6/usr/bin/g++-4.6 --version
# g++ (Ubuntu/Linaro 4.6.3-1ubuntu5) 4.6.3
```

## Required Libraries at Build Time

gcc 4.6 links against its own support libraries. They live under `/home/hp/gcc-4.6/usr/lib/` and must be on `LD_LIBRARY_PATH`:

```
/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu/   # libmpc.so.2, libgmp.so.10, libmpfr.so.4
/home/hp/gcc-4.6/usr/lib/                     # libopcodes-2.22-system.so (for as/ld)
/home/hp/gcc-4.6/usr/lib32/                   # 32-bit libstdc++ for -m32 builds
```

```bash
export LD_LIBRARY_PATH=/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu:\
/home/hp/gcc-4.6/usr/lib:/home/hp/gcc-4.6/usr/lib32:$LD_LIBRARY_PATH
```

## Environment for Building

```bash
export SRCROOT=/home/hp/proj/git/portal2-linux/portal2_src-main/portal2_src-main
export CC=/home/hp/gcc-4.6/usr/bin/gcc-4.6
export CXX=/home/hp/gcc-4.6/usr/bin/g++-4.6
export AR=/home/hp/gcc-4.6/usr/bin/ar
export PATH=/home/hp/gcc-4.6/usr/bin:$PATH
export LD_LIBRARY_PATH=/home/hp/gcc-4.6/usr/lib/x86_64-linux-gnu:\
/home/hp/gcc-4.6/usr/lib:/home/hp/gcc-4.6/usr/lib32:$LD_LIBRARY_PATH
```

## Why Not Install Over System gcc?

- System gcc is 14.2.0; installing 4.6.3 over it would break the host's libc/toolchain chain.
- Extraction to `/home/hp/gcc-4.6/` keeps it fully isolated and per-project.
- No `sudo` required.

---
