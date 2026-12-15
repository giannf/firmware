#!/usr/bin/env bash
# Host test of firmware/core/sensor.c (the image sensor table and its detection), built for AV130 and for AV100.
# ASan/UBSan. No camera.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
CC=${HOST_CC:-cc}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
SRC=$REPO/firmware/core

for board in av130 av100; do
    def=
    [ "$board" = av100 ] && def=-DAK_BOARD_AV100
    "$CC" -std=gnu99 -Wall -Wextra -Werror -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined $def \
        -I"$SRC" "-DSENSOR_MODULES_PATH=\"$WORK/modules\"" "-DVIDEO_CFG_PATH=\"$WORK/video\"" -o "$WORK/sensor_test_$board" \
        "$REPO/tests/native/sensor_test.c" "$SRC/sensor.c" "$SRC/video_cfg.c" -pthread
    echo "== $board"
    "$WORK/sensor_test_$board"
done
