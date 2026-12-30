# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

cpmtools (v2.25) is a set of C command-line tools for accessing CP/M file system images/devices, analogous to mtools. It builds with autoconf + a plain Makefile; there is no unit test framework. The repository is `deltecent/cpmtools` on GitHub, with `master` as the default branch.

## Build

```
./configure            # generates Makefile, config.h and the *.1/*.5 man pages from *.in
make                   # builds cpmls cpmrm cpmcp cpmchmod cpmchattr mkfs.cpm fsck.cpm (+ fsed.cpm if curses found)
sh .github/scripts/smoke-test.sh .   # round-trip test of the built tools; this is what CI runs
make fsck.test         # runs fsck.cpm -n against each image in badfs/ (errors are expected, output is not checked)
make depend            # regenerate .depend (header deps; uses gcc -MM)
make install | clean | distclean
```

Useful `configure` options: `--with-diskdefs=PATH` (default `${datarootdir}/diskdefs`), `--with-defformat=NAME` (default `ibm-3740`), `--with-libdsk=PATH` (switches the device backend from `posix` to `libdsk`).

- `Makefile`, `config.h`, and the man pages `cpm.5`, `cpm*.1`, `diskdefs.5`, etc. are generated from `*.in` files — edit the `.in` versions (and `configure.in`; the committed `configure` is generated from it, version/date live in `configure.in`). `configure` and the man pages are committed, so regenerate them (`autoconf && ./configure`) and commit them with their sources.
- GCC builds use a strict warning set (`-Wall -Wextra -Wshadow -Wmissing-prototypes -pedantic ...`, see `configure.in`); keep new code warning-free.
- The smoke test covers the formats `ibm-3740`, `altair` and `altairmini` and checks Altair hard sector details; extend it when adding or fixing formats.
- There is no single-test runner. To exercise one case, run e.g. `./fsck.cpm -f ibm-3740 -n badfs/extno`. Note that `badfs/` images are used with `-n` (no repair) — don't run fsck on them without `-n` or the fixtures will be modified. Tools find `diskdefs` in the current directory first, then at the compiled-in `DISKDEFS` path, so running from the repo root uses the local file.

## CI and releases

- `.github/workflows/ci.yml` builds and smoke-tests on Linux, macOS and Windows for every pull request and push to `master`.
- To release: update `VERSION` and `UPDATED` in `configure.in`, regenerate `configure` and the man pages, add the changes to `NEWS`, update the version in this file and, if needed, `README.md`, and merge. Then push an annotated tag `vX.YY` (it must match `VERSION`). `.github/workflows/release.yml` builds the binaries for all platforms and creates a **draft** GitHub release, which is then given its notes and published by hand.

## Architecture

All tools share one library-like core, `cpmfs.c`/`cpmfs.h`, which implements a simulated Unix-like VFS (inodes, `cpmNamei`, `cpmOpen/Read/Write/Close`, `cpmCreat`, `cpmUnlink`, `cpmReaddir`, `cpmAttrGet/Set`, ...) over a CP/M directory. Each tool (`cpmls.c`, `cpmcp.c`, `cpmrm.c`, `cpmchmod.c`, `cpmchattr.c`, `mkfs.cpm.c`, `fsck.cpm.c`, `fsed.cpm.c`) is a thin `main()` that parses options with the bundled GNU `getopt*.c`, calls `cpmReadSuper`, then uses the `cpm*` API. Each tool defines `cmd` (its name, used in error messages) and reads the format from `-f` or the `CPMTOOLSFMT` env var, falling back to the compile-time `FORMAT`.

Key points that span files:

- **Disk geometry** comes from `diskdefs` (parsed by `diskdefReadSuper` in `cpmfs.c`; format documented in `diskdefs.5.in`). Each `diskdef` block sets seclen/tracks/sectrk/blocksize/maxdir/skew/boottrk/os etc.; the `os` value selects `CPMFS_*` feature flags in `cpmfs.h` (HI_USER, CPM3_DATES, DS_DATES, EXACT_SIZE...). `libdsk:format` entries are only used with the libdsk backend. A separate path (`amsReadSuper`) handles Amstrad PCW boot-sector-described discs.
- **Device layer**: `device.h` defines `struct Device` with sector-level `Device_open/readSector/writeSector/close`; the implementation is chosen at configure time via `DEVICE` (`device_posix.c` or `device_libdsk.c`). `device_win32.c` is referenced in `.depend` but was removed in 2.23; Windows builds (MinGW-w64, without `fsed.cpm`) use `device_posix.c`, and `cpmfs.c` holds the `_WIN32` specifics. Sector addressing applies the diskdef skew table and boot-track offset.
- **Inodes are synthetic**: inode numbers map to the lowest-numbered extent of a file; extra inodes after `maxdir` are the root directory, the pseudo-file `[passwd]` and `[label]` (see the comments at the top of `cpmfs.c`). `struct PhysDirectoryEntry` in `cpmdir.h` is the on-disk 32-byte directory entry; `ISFILECHAR`/`EXTENT` macros live there.
- **Hard sector images** (`hardsector altair` for the MITS 88-DCDD 8" disk and FDC+ 8 MB drive, `hardsector altairmini` for the 88-MDS Minidisk): `device_posix.c` maps each CP/M 128-byte sector to a 137-byte slot and generates/verifies the track byte, stop byte and checksum. The sector number in the header is written but not checked when reading, because CP/M ignores it. System-track and data-track layouts differ; data tracks start at 6 (`altair`, tracks mod 128) or 4 (`altairmini`). Only `altair` applies the Altair skew (`(sector*17)%32`, data tracks only). `skewtab` in the diskdef is the CP/M BIOS translate table, not the physical order. `mkfs.cpm` writes a raw image first and then reformats it through the device. Unsupported with libdsk.
- **Reserved directory blocks**: computed from `maxdir` unless the diskdef sets `dirblks`, which is needed when the BIOS's AL0/AL1 reserve more blocks than the directory fills (e.g. `altair`). `altair-2.24` keeps the layout without `dirblks`, for reading images written by 2.24.
- **Allocation** is tracked in an in-memory allocation vector (`alv`); directory and datestamp changes are marked dirty and flushed in `cpmSync`/`cpmUmount`, so callers must call `cpmUmount` to persist writes.
- **User numbers** are specified as `user:file`; CP/M `/` in names is mapped to `,` on the host. Passwords are ignored (exposed read-only via `[passwd]`).
- `cpmfs.c` uses `/*{{{*/ ... /*}}}*/` fold markers around sections — preserve them when editing.
