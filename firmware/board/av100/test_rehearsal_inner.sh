# shellcheck shell=sh
# Only run in the disposable BusyBox container launched by test_main_sh.sh.
set -eu
# shellcheck source=firmware/board/av100/test_stock_env.sh
. /t/test_stock_env.sh
C=/tmp/sdcard
R=$C/rehearsal
LOG=$C/rehearsal.log
files="ak_rtsp hbfeed osl camera-relay main.sh erased-128k rescue.md5"
# Record the stock shutdown boundary. Run the actual handover with fake
# programs, a simulated mount and one iteration of the log copier.
# shellcheck disable=SC2016 # The generated script expands its own arguments.
sed -e "s/@FILES@/$files/" -e 's/^kill9() .*/kill9() { echo "$1" >> \/tmp\/stops; }/' \
    -e 's/^mount .*/:/' -e 's/k -lt 400/k -lt 1/' -e 's/sleep 3; k=/sleep 0; k=/' \
    /t/card/go.rehearsal.in > /tmp/go
setup() {
    rm -rf "$C" /tmp/stops /tmp/started
    mkdir -p "$R"
    for f in $files; do printf '#!/bin/sh\nexit 0\n' > "$R/$f"; done
    # shellcheck disable=SC2016 # Expanded when the fake main.sh runs.
    printf '%s\n' '#!/bin/sh' 'echo "$OPENLSC_REHEARSAL" > /tmp/started' > "$R/main.sh"
    (cd "$R"; for f in $files; do md5sum "$f"; done) > "$R/MD5SUMS"
}
fail() { echo "FAIL $*"; exit 1; }
reject() {
    rm -f /tmp/stops /tmp/started
    sh "${2:-/tmp/go}" >/dev/null 2>&1 || :
    [ ! -e /tmp/stops ] && [ ! -e /tmp/started ] || fail "$1 stopped stock"
    echo "ok   $1"
}
boot() {
    rm -f /tmp/stops /tmp/started
    sh /tmp/go >/dev/null 2>&1 || fail "boot $1"
    i=0
    while [ ! -s /tmp/started ] || [ ! -s "$C/rehearsal-uptime.$1" ]; do
        i=$((i + 1)); [ "$i" -lt 100 ] || fail "handover $1"
        usleep 20000
    done
    [ "$(cat /tmp/started)" = 1 ] && [ -s /tmp/stops ] || fail "rehearsal flag"
    echo "ok   handover $1"
}

setup; rm "$R/MD5SUMS"; reject "missing manifest"
setup; rm "$R/osl"; reject "missing payload"
setup; : > "$R/osl"; reject "empty payload"
setup; echo bad >> "$R/osl"; reject "corrupt payload"
setup; sed -i '/ osl$/d' "$R/MD5SUMS"; reject "missing entry"
rm "$R/osl"; reject "missing payload and entry"
setup; sed -i '/ osl$/s/^./x/' "$R/MD5SUMS"; reject "invalid digest"
setup; sed -i '/ osl$/p' "$R/MD5SUMS"; reject "duplicate entry"
setup; ln -s /proc/version "$LOG"; reject "read-only log"
setup; mkdir "$LOG"; reject "invalid log"
setup; : > "$LOG"
# Limit regular file growth to zero after staging hbfeed, just before the append.
sed '/^log "boot .*reserved"/i ulimit -f 0' /tmp/go > /tmp/full
reject "no space for reservation" /tmp/full
[ ! -s "$LOG" ] || fail "full log"
setup
# shellcheck disable=SC2016 # Match the literal BusyBox command.
sed 's/&& \$BB sync;/\&\& false;/' /tmp/go > /tmp/nosync
reject "sync failure" /tmp/nosync
setup
# shellcheck disable=SC2016 # Expanded by the generated script.
sed '/^confirmed=/i : > "$LOG"' /tmp/go > /tmp/lost
reject "reservation missing on readback" /tmp/lost
setup
for id in 1 2 3 4 5 6; do boot "$id"; done
reject "six fresh attempts exhaust the default limit"
setup
printf '%s\n' 'osl does not match MD5SUMS' '[10] boot 2: stock stopped, programs copied; handing over to main.sh (rehearsal)' > "$LOG"
echo keep > "$C/rehearsal-ak.2.log"
echo keep > "$C/rehearsal-rescue.3.log"
boot 4
[ "$(cat "$C/rehearsal-ak.2.log" "$C/rehearsal-rescue.3.log")" = "$(printf 'keep\nkeep')" ] || fail "old logs"
echo '[15] boot 5: rehearsal reserved' >> "$LOG"
OPENLSC_REHEARSAL_MAX=3 reject "interrupted reservation counts"
boot 6
boot 7
boot 8
reject "seventh attempt"
reject "cap still enforced"
rm "$LOG"
boot 1

# Person detection: the helper is a checked payload and is linked to stock's own app_media and model.
# shellcheck disable=SC2016 # The generated script expands its own arguments.
sed -e "s/@FILES@/$files openlsc_npu/" -e 's/^kill9() .*/kill9() { echo "$1" >> \/tmp\/stops; }/' \
    -e 's/^mount .*/:/' -e 's/k -lt 400/k -lt 1/' -e 's/sleep 3; k=/sleep 0; k=/' \
    /t/card/go.rehearsal.in > /tmp/go_npu
setup_npu() {
    setup
    printf '#!/bin/sh\nexit 0\n' > "$R/openlsc_npu"
    (cd "$R"; md5sum openlsc_npu) >> "$R/MD5SUMS"
}
rm -rf /usr/bin/openlsc_npu /usr/lib/openlsc_npu
setup; boot 1
[ ! -e /usr/bin/openlsc_npu ] && [ ! -e /usr/lib/openlsc_npu ] || fail "helper installed without --npu"
echo "ok   no helper without --npu"
setup_npu; echo bad >> "$R/openlsc_npu"; reject "corrupt helper" /tmp/go_npu
[ ! -e /usr/bin/openlsc_npu ] || fail "corrupt helper installed"
setup_npu; rm "$R/openlsc_npu"; reject "missing helper" /tmp/go_npu
setup_npu
rm -f /tmp/stops /tmp/started
sh /tmp/go_npu >/dev/null 2>&1 || fail "helper boot"
i=0; while [ ! -s /tmp/started ]; do i=$((i + 1)); [ "$i" -lt 100 ] || fail "helper handover"; usleep 20000; done
[ -x /usr/bin/openlsc_npu ] && [ -L /usr/lib/openlsc_npu/app_media ] && [ -L /usr/lib/openlsc_npu/svp_param.bin ] || fail "helper links"
[ "$(ls -l /usr/lib/openlsc_npu/app_media | awk '{print $NF}')" = /bin/app_media ] &&
    [ "$(ls -l /usr/lib/openlsc_npu/svp_param.bin | awk '{print $NF}')" = /sbin/svp_param.bin ] || fail "helper link targets"
echo "ok   helper installed and linked to the stock app_media and model"

# Motion and person settings from the card are placed where md.c reads them.
rm -f /etc/config/openlsc/md
setup; boot 1
[ ! -e /etc/config/openlsc/md ] || fail "md without card file"
echo "ok   no md file without openlsc/md"
setup; mkdir -p "$C/openlsc"; printf 'enabled=1\nperson=1\n' > "$C/openlsc/md"; boot 1
[ "$(cat /etc/config/openlsc/md)" = "$(printf 'enabled=1\nperson=1')" ] || fail "md settings"
echo "ok   md settings seeded from the card"
