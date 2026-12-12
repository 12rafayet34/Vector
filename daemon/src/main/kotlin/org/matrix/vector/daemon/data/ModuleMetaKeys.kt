package org.matrix.vector.daemon.data

/**
 * Single source of truth for the module detection/metadata keys used by this build.
 *
 * Stock LSPosed/Vector recognises modules by the well-known `xposedmodule`,
 * `xposedminversion`, `xposedscope`, `META-INF/xposed` files and `assets/xposed_init`
 * strings. Detectors look for exactly those strings, so this build replaces them
 * with `rk`-prefixed keys. The runtime hooking API is untouched — only the
 * detection/metadata layer changes.
 *
 * The manager-ui module cannot depend on the daemon, so its
 * `ModuleDetection` keeps the same values as private constants; keep them in
 * step with this object.
 */
object ModuleMetaKeys {
    // Legacy AndroidManifest.xml <meta-data> names.
    const val META_MODULE = "rkmodule"
    const val META_MIN_VERSION = "rkminversion"
    const val META_DESCRIPTION = "rkdescription"
    const val META_SCOPE = "rkscope"
    const val META_SHARED_PREFS = "rksharedprefs"

    // Legacy asset entry files (the class list for the legacy bridge).
    const val ASSET_LEGACY_INIT = "assets/rk_init"
    const val ASSET_NATIVE_INIT = "assets/rk_native"

    // Modern libxposed file-based API (directory + files).
    const val DIR = "META-INF/rk/"
    const val MODULE_PROP = "META-INF/rk/module.prop"
    const val SCOPE_LIST = "META-INF/rk/scope.list"
    const val JAVA_INIT_LIST = "META-INF/rk/java_init.list"
    const val NATIVE_INIT_LIST = "META-INF/rk/native_init.list"

    // module.prop property names.
    const val PROP_MIN_API = "minApi"
    const val PROP_TARGET_API = "targetApi"
    const val PROP_STATIC_SCOPE = "fixedScope"
    const val PROP_AUTO_HOT_RELOAD = "hotReload"
}
