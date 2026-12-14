#!/system/bin/sh
# SPDX-License-Identifier: Apache-2.0
#
# Module uninstall hook.
#
# Stop the daemon and undo everything it left behind. The daemon owns the
# dex2oat wrapper bind-mounts (in a private mount namespace), shadows
# /data/resource-cache the same way, and registers the apex dex2oat paths in
# the root manager's umount list. If any of that is left in place after the
# module is removed the apex dex2oat paths stay shadowed and every dex2oat
# run - and any module that depends on it - breaks until a reboot.
#
# Everything here is best effort: the hook runs before the module directory
# is removed and must never abort the removal itself.

# 1. Stop the daemon. Killing it tears down its mount namespace, which is
#    what actually owns the wrapper bind-mounts. Match by nice-name, class
#    and module path so a renamed/restarted daemon is still found.
pkill -9 -f rkdsvc 2>/dev/null
pkill -9 -f org.matrix.vector.daemon 2>/dev/null
pkill -9 -f "/data/adb/dusk/rk" 2>/dev/null

# Give the namespaces a moment to collapse before unmounting.
sleep 1

# 2. Unmount any wrapper bind-mount that leaked into this namespace (only
#    possible if the daemon's unshare/rslave failed to isolate it). Try a
#    normal unmount first and fall back to a lazy one for a busy target.
for _mnt in \
    /apex/com.android.runtime/bin/dex2oat \
    /apex/com.android.runtime/bin/dex2oatd \
    /apex/com.android.runtime/bin/dex2oat64 \
    /apex/com.android.runtime/bin/dex2oatd64 \
    /apex/com.android.art/bin/dex2oat32 \
    /apex/com.android.art/bin/dex2oatd32 \
    /apex/com.android.art/bin/dex2oat64 \
    /apex/com.android.art/bin/dex2oatd64 \
    /data/resource-cache; do
    umount "$_mnt" 2>/dev/null || umount -l "$_mnt" 2>/dev/null
done

# 3. Drop the umount entries the service script registered with the loader,
#    so it stops hiding the dex2oat paths from app processes.
if [ -x /data/adb/.dusk ]; then
    for _dex in \
        /apex/com.android.runtime/bin/dex2oat \
        /apex/com.android.runtime/bin/dex2oatd \
        /apex/com.android.runtime/bin/dex2oat64 \
        /apex/com.android.runtime/bin/dex2oatd64 \
        /apex/com.android.art/bin/dex2oat32 \
        /apex/com.android.art/bin/dex2oatd32 \
        /apex/com.android.art/bin/dex2oat64 \
        /apex/com.android.art/bin/dex2oatd64; do
        /data/adb/.dusk kernel umount del "$_dex" 2>/dev/null
    done
fi

rm -rf /data/adb/dusk/rk
