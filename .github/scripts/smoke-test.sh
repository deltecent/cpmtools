#!/bin/sh
# Round-trip smoke test for the cpmtools binaries in directory $1 (default .).
# Run it from the source tree so the tools pick up ./diskdefs. Set EXEEXT=.exe
# on Windows.
#
# For each format: make a file system, copy binary data in (every byte value,
# so text-mode translation would show), list it, copy it back out, compare,
# check the file system, remove the file and check again.
set -eu

bin=${1:-.}
exe=${EXEEXT:-}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

run() {
    tool=$1; shift
    "$bin/$tool$exe" "$@"
}

# 256 byte values, repeated to span several blocks and extents
i=0
while [ $i -lt 256 ]; do
    printf "\\$(printf %03o $i)"
    i=$((i+1))
done > "$work/bytes"
: > "$work/data.bin"
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 \
         21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40; do
    cat "$work/bytes" >> "$work/data.bin"
done

for fmt in ibm-3740 altair altairmini; do
    echo "== $fmt"
    img=$work/$fmt.img
    run mkfs.cpm -f "$fmt" "$img"
    run cpmcp -f "$fmt" "$img" "$work/data.bin" 0:data.bin
    run cpmls -f "$fmt" -l "$img"
    run cpmcp -f "$fmt" "$img" 0:data.bin "$work/out.bin"
    cmp "$work/data.bin" "$work/out.bin"
    rm -f "$work/out.bin"
    run cpmchattr -f "$fmt" "$img" r 0:data.bin
    run cpmchattr -f "$fmt" "$img" n 0:data.bin
    run fsck.cpm -f "$fmt" -n "$img"
    run cpmrm -f "$fmt" "$img" 0:data.bin
    if [ -n "$(run cpmls -f "$fmt" "$img")" ]; then
        echo "error: $fmt: file still listed after cpmrm" >&2
        exit 1
    fi
    run fsck.cpm -f "$fmt" -n "$img"
done

echo "== altair hard sector details"
img=$work/hs.img
cat "$work/data.bin" "$work/data.bin" > "$work/big.bin"
run mkfs.cpm -f altair "$img"
run cpmcp -f altair "$img" "$work/big.bin" 0:big.bin
# Blocks 0 and 1 are reserved: the first block pointer (directory at track 2,
# slot 0, data at byte 3, pointers at byte 16) must be 2.
block=$(od -An -tu1 -j $((2*32*137+3+16)) -N 1 "$img" | tr -d ' ')
if [ "$block" != 2 ]; then
    echo "error: altair: first file block is $block, expected 2" >&2
    exit 1
fi
# A sector number CP/M would not check must not prevent reading: store the
# physical slot number (17) in the header of track 6, sector 1.
printf '\021' | dd of="$img" bs=1 seek=$(((6*32+17)*137+1)) conv=notrunc 2>/dev/null
run cpmcp -f altair "$img" 0:big.bin "$work/out.bin"
cmp "$work/big.bin" "$work/out.bin"
rm -f "$work/out.bin"
# Corrupt data must still be rejected.
printf '\377\377' | dd of="$img" bs=1 seek=$(((6*32+17)*137+7)) conv=notrunc 2>/dev/null
if run cpmcp -f altair "$img" 0:big.bin "$work/out.bin" 2>/dev/null; then
    echo "error: altair: bad checksum not detected" >&2
    exit 1
fi
rm -f "$work/out.bin"

echo "== altairmini hard sector details"
img=$work/mini.img
run mkfs.cpm -f altairmini "$img"
size=$(wc -c < "$img" | tr -d ' ')
if [ "$size" != $((35*16*137)) ]; then
    echo "error: altairmini: image size is $size" >&2
    exit 1
fi
# Track 3 is the last system track (bytes 0-2: track, 0, 1), track 4 the first
# data track (track, sector, 0), and slots are in sector order (no skew).
sys=$(od -An -tu1 -j $(((3*16+5)*137)) -N 3 "$img" | tr -s ' ' | sed 's/^ //;s/ $//')
dat=$(od -An -tu1 -j $(((4*16+5)*137)) -N 3 "$img" | tr -s ' ' | sed 's/^ //;s/ $//')
if [ "$sys" != "131 0 1" ] || [ "$dat" != "132 5 0" ]; then
    echo "error: altairmini: unexpected headers: $sys / $dat" >&2
    exit 1
fi

echo "smoke test passed"
