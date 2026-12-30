# cpmtools

This package allows access to CP/M file systems, similar to the well-known mtools package, which accesses MS-DOS file systems. It works on disk images, for example for file exchange with an emulator, as well as on floppy devices.

This is a version of Michael Haardt's [cpmtools](http://www.moria.de/~michael/cpmtools/), based on 2.23, that adds support for MITS Altair hard sector disk images. See [NEWS](NEWS) for the changes in each version.

## Tools

| Tool | Purpose |
|---|---|
| `cpmls` | List sorted directory with output similar to `ls`, `DIR`, P2DOS `DIR` and CP/M 3 `DIR[FULL]` |
| `cpmcp` | Copy files from and to CP/M file systems |
| `cpmrm` | Erase files from CP/M file systems |
| `cpmchmod` | Change file permissions |
| `cpmchattr` | Change file attributes |
| `mkfs.cpm` | Make a CP/M file system |
| `fsck.cpm` | Check and repair a CP/M file system (only simple errors can be repaired so far) |
| `fsed.cpm` | View a CP/M file system |

There are manual pages for everything, including the CP/M file system format (`cpm(5)`) and the disk definitions (`diskdefs(5)`).

## Installation

### Prebuilt binaries

Binaries for Linux (x86_64, arm64), macOS (universal) and Windows (x86_64) are attached to the [GitHub releases](https://github.com/deltecent/cpmtools/releases).

**Linux and macOS:** the archives are laid out like `/usr/local`. Install one with:

```
sudo tar -C /usr/local --strip-components=1 -xzf cpmtools-VERSION-PLATFORM.tar.gz
```

**Windows:** unpack the zip anywhere and keep `diskdefs` in the same directory as the `.exe` files. `fsed.cpm` is not included for Windows.

### Building from source

cpmtools should compile and work out of the box on each POSIX compliant system. `fsed.cpm` is only built if curses is found.

```
./configure
make
sudo make install
```

On Windows, build it with MinGW-w64 in an MSYS2 shell. Useful `configure` options are:

| Option | Purpose |
|---|---|
| `--with-diskdefs=PATH` | Location of the installed `diskdefs` file |
| `--with-defformat=NAME` | Default disk format (`ibm-3740`) |
| `--with-libdsk=PATH` | Access disks through LibDsk; hard sector images are not available then |

## Usage

Select the disk format with `-f` or the environment variable `CPMTOOLSFMT`. The formats are defined in the file `diskdefs`; one in the current directory is used in preference to the installed one. Files on the CP/M side are written as `user:file`.

```
mkfs.cpm -f ibm-3740 disk.img                 # make an empty file system
cpmcp -f ibm-3740 disk.img hello.com 0:       # copy a file to user 0
cpmls -f ibm-3740 -l disk.img                 # list the directory
cpmcp -f ibm-3740 disk.img '0:*.com' .        # copy files from the image
cpmrm -f ibm-3740 disk.img 0:hello.com        # erase a file
fsck.cpm -f ibm-3740 -n disk.img              # check without repairing
```

All CP/M file system features are supported. Password protection is ignored, because passwords are easy to decrypt, but the pseudo file `[passwd]` contains them, if you are curious what your old password has been. The disk label is read as the special file `[label]`.

## Altair disk images

These formats read and write images made of 137 byte hard sectors, including the sector headers and checksums:

| Format | Disk |
|---|---|
| `altair` | MITS 88-DCDD 8" floppy disk |
| `altairmini` | MITS 88-MDS 5.25" Minidisk |
| `fdcplus8mb` | FDC+ 8 MB virtual drive |
| `altair-2.24` | 8" images written by cpmtools 2.24, see below |

```
cpmls -f altairmini -D minidisk.dsk
```

cpmtools 2.24 could store files in a block of 8" disks that CP/M reserves for the directory. If `fsck.cpm -f altair` reports a bad block number, **do not let it remove the file**. Move the file instead:

```
cpmcp -f altair-2.24 disk.dsk 0:file.com file.com
cpmrm -f altair-2.24 disk.dsk 0:file.com
cpmcp -f altair disk.dsk file.com 0:file.com
```

## License

cpmtools is copyright Michael Haardt. The manual pages list further authors.

This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation; either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the [GNU General Public License](COPYING) for more details.
