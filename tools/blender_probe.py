import importlib
import sys
import traceback

import bpy

print('BLENDER', bpy.app.version_string)
print('USER_RESOURCES', bpy.utils.resource_path('USER'))
print('EXTENSIONS', bpy.utils.user_resource('EXTENSIONS'))

try:
    import addon_utils
    print('sollumz check', addon_utils.check('bl_ext.user_default.sollumz'))
    try:
        bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
    except Exception:
        traceback.print_exc()
    mod = importlib.import_module('bl_ext.user_default.sollumz.dependencies')
    print('site_packages', mod.site_packages_path())
    print('szio available', mod.IS_SZIO_AVAILABLE, 'native', mod.IS_SZIO_NATIVE_AVAILABLE)
    print('state', mod.dependencies_available_state())
except Exception:
    traceback.print_exc()
