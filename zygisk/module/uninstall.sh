#!/system/bin/sh
# SPDX-License-Identifier: Apache-2.0
#
# Module uninstall hook.
#
# Removes everything this module ever put on the device, wherever it put it:
#
#   * the daemon's process, and with it its private mount namespace;
#   * the dex2oat wrapper bind-mounts and the /data/resource-cache shadow it owned;
#   * the umount entries it registered with the root manager's loader;
#   * the searchable directory it created under /data/misc for system_server's benefit;
#   * the copies it left in /data/local/tmp, which every app can read;
#   * the installer zips it left in /data/local/tmp and in Downloads;
#   * the manager APK, both as an installed package and as the copy the parasite drops into the
#     host's cache on Android 9 and older;
#   * its private directory, and the legacy module directory of builds that used the old id;
#   * the module tree itself.
#
# Everything here is best effort: the hook runs before the module directory is removed and must
# never abort the removal itself.

MODDIR="${0%/*}"
case "$MODDIR" in
    /*) ;;
    *) MODDIR="$(pwd)" ;;
esac
[ "$MODDIR" != "/" ] || MODDIR=""

# 1. Stop the daemon. Killing it tears down its mount namespace, which is what actually owns the
#    wrapper bind-mounts. Match by nice-name, class and module path so a renamed/restarted daemon
#    is still found.
pkill -9 -f rkdsvc 2>/dev/null || true
pkill -9 -f org.matrix.vector.daemon 2>/dev/null || true
pkill -9 -f "/data/adb/dusk/rk" 2>/dev/null || true

# Give the namespaces a moment to collapse before unmounting.
sleep 1

# 2. Unmount any wrapper bind-mount that leaked into this namespace (only possible if the
#    daemon's unshare/rslave failed to isolate it). Try a normal unmount first and fall back to a
#    lazy one for a busy target.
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
    umount "$_mnt" 2>/dev/null || umount -l "$_mnt" 2>/dev/null || true
done

# 3. Drop the umount entries the service script registered with the loader, so it stops hiding the
#    dex2oat paths from app processes. Same binary discovery as service.sh: the loader may be
#    `ksud` (stock KernelSU and BakaSU), or an earlier fork's `duskd`/`.dusk`.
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
        "$KSUTIL" kernel umount del "$_dex" 2>/dev/null || true
    done
fi

# 4. The directory the daemon creates under /data/misc carries a random name, so it is found by
#    what it is rather than by what it is called: `rkd` is the SELinux type this module declares
#    and the only thing ever labelled with it. Scanning also catches the directory of an older
#    install whose name was recorded in a database that no longer exists.
for _dir in /data/misc/*; do
    [ -d "$_dir" ] || continue
    case "$(ls -Zd "$_dir" 2>/dev/null | cut -d' ' -f1)" in
        *:rkd:*) rm -rf "$_dir" ;;
    esac
done

# 5. /data/local/tmp is readable by every app, so a copy of the daemon, of the manager, or of an
#    installer zip left there is a label on the device. `.d` and `.u` are the debug names the
#    scripts use; the rest are what earlier builds wrote. Downloads holds the same zips.
rm -f /data/local/tmp/svc.apk /data/local/tmp/ui.apk /data/local/tmp/.d /data/local/tmp/.u
rm -f /data/local/tmp/Rafayet-*.zip /data/local/tmp/Vector-*.zip
rm -f /sdcard/Download/Rafayet-*.zip /sdcard/Download/Vector-*.zip

# 6. The manager, as a package (its applicationId names it plainly in `pm list packages`) and as
#    the copy the parasite writes into the host's cache on Android 9 and older.
#
#    This hook runs at boot, where `pm` is not up yet, so the request is retried from a detached
#    shell until the package service answers. A parasitic manager was never installed at all, in
#    which case the first successful listing already shows there is nothing to remove.
rm -f /data/data/com.android.shell/cache/.m \
    /data/data/com.android.shell/cache/vector-ui.apk \
    /data/data/com.android.shell/cache/lsposed.apk
(
    _i=0
    _pkgs=""
    while [ "$_i" -lt 60 ]; do
        _pkgs=$(pm list packages 2>/dev/null)
        [ -n "$_pkgs" ] && break
        _i=$((_i + 1))
        sleep 5
    done
    for _pkg in com.msvc.core com.rafayet.msvc; do
        case "$_pkgs" in
            *"package:$_pkg"*) pm uninstall "$_pkg" >/dev/null 2>&1 ;;
        esac
    done
) >/dev/null 2>&1 &

# 7. The daemon's private directory. `dusk` is the root manager's own, so it is only removed when
#    this module was the last thing in it.
rm -rf /data/adb/dusk/rk
rmdir /data/adb/dusk 2>/dev/null || true

# 8. Module directories of builds that used the old id, the stock modules root, and a staged
#    update of this module that never got promoted. The live directory is left to step 9, which
#    runs detached: this script is being read from it.
for _root in /data/adb/pmods /data/adb/modules; do
    rm -rf "$_root/rafayet"
done
for _root in /data/adb/pmods_update /data/adb/modules_update; do
    rm -rf "$_root/rafayet" "$_root/r5k"
done

# 9. The module tree itself, last and detached: it is the directory this script is being read
#    from, and a shell that is still reading a deleted script does not survive to the next line.
if [ -f "$MODDIR/module.prop" ] && [ -f "$MODDIR/service.sh" ]; then
    ( sleep 1; rm -rf "$MODDIR" ) >/dev/null 2>&1 &
fi
