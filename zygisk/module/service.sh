# Extract the directory path and change directory 
MODDIR="${0%/*}"
cd "$MODDIR" || exit 1

# A root manager runs this script with its own busybox, but a manual bootstrap has nothing in
# front of it except Android's utilities, so this is written for toybox's unshare: it makes a
# mount namespace with -m and takes no propagation flag. The namespace therefore marks its own
# root slave before handing over, which is what keeps the daemon's dex2oat bind-mounts out of
# the global one.
unshare -m /system/bin/sh -c '
    mount -o rslave none / || echo "rk: this mount namespace stays shared" >&2
    exec "$0" "$@"
' "$MODDIR/svcd" "$@" &

# Hide the dex2oat wrapper bind-mounts from app processes (mount-token
# detection) via the root manager's umount list. System processes such as
# installd/dex2oat still see them, so the wrapper keeps working.
#
# The binary that owns the umount list differs by manager: stock KernelSU and
# its forks (BakaSU included) keep `ksud` on PATH and at /data/adb/ksud, while
# earlier forks of this project's manager renamed it to `.dusk`/`duskd`.
KSUTIL=""
for _c in ksud /data/adb/ksud /data/adb/.dusk duskd; do
    case "$_c" in
        */*)
            if [ -x "$_c" ]; then KSUTIL="$_c"; break; fi
            ;;
        *)
            if command -v "$_c" >/dev/null 2>&1; then KSUTIL="$_c"; break; fi
            ;;
    esac
done
if [ -n "$KSUTIL" ]; then
    for _dex in \
        /apex/com.android.runtime/bin/dex2oat \
        /apex/com.android.runtime/bin/dex2oatd \
        /apex/com.android.runtime/bin/dex2oat64 \
        /apex/com.android.runtime/bin/dex2oatd64 \
        /apex/com.android.art/bin/dex2oat32 \
        /apex/com.android.art/bin/dex2oatd32 \
        /apex/com.android.art/bin/dex2oat64 \
        /apex/com.android.art/bin/dex2oatd64; do
        "$KSUTIL" kernel umount add "$_dex" 2>/dev/null || true
    done
fi
