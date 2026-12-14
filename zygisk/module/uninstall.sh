#!/system/bin/sh
# SPDX-License-Identifier: Apache-2.0
#
# Module uninstall hook.
#
# Stop the daemon and undo everything it left behind. The daemon owns the
# dex2oat wrapper bind-mounts (in a private mount namespace) and registers
# the apex dex2oat paths in the root manager's umount list. If either is
# left in place after the module is removed the apex dex2oat paths stay
# shadowed and every dex2oat run - and any module that depends on it -
# breaks until a reboot.

# 1. Stop the daemon. Killing it tears down its mount namespace, which is
#    what actually owns the dex2oat wrapper mounts.
pkill -f "rkdsvc" 2>/dev/null
pkill -f "org.matrix.vector.daemon" 2>/dev/null

# 2. Best effort: unmount any dex2oat wrapper mount that leaked into this
#    namespace (only possible if the daemon's unshare/rslave failed to
#    isolate it). Harmless when nothing is mounted there.
for _dex in \
    /apex/com.android.runtime/bin/dex2oat \
    /apex/com.android.runtime/bin/dex2oatd \
    /apex/com.android.runtime/bin/dex2oat64 \
    /apex/com.android.runtime/bin/dex2oatd64 \
    /apex/com.android.art/bin/dex2oat32 \
    /apex/com.android.art/bin/dex2oatd32 \
    /apex/com.android.art/bin/dex2oat64 \
    /apex/com.android.art/bin/dex2oatd64; do
    umount "$_dex" 2>/dev/null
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
