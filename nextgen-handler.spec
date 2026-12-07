# -*- mode: python ; coding: utf-8 -*-
# PyInstaller spec for the NextGEN Handler (one-file standalone binary).
#
# Build (Windows):  .\build-windows-exe.ps1
# Build (manual):   pyinstaller --noconfirm nextgen-handler.spec
#
# Output: dist/nextgen-handler(.exe)
# The same spec works on Linux (produces dist/nextgen-handler).

import os

_here = os.path.abspath(SPECPATH)
_icon = os.path.join(_here, 'nextgen-handler-gui', 'src-tauri', 'icons', 'icon.ico')
_icon = _icon if os.path.exists(_icon) else None

a = Analysis(
    ['nextgen-handler.py'],
    pathex=[_here],
    binaries=[],
    datas=[],
    # ctypes.wintypes is imported lazily inside the Windows hook code.
    hiddenimports=['ctypes.wintypes'],
    hookspath=[],
    hooksconfig={},
    runtime_hooks=[],
    excludes=[],
    noarchive=False,
)

pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    a.binaries,
    a.datas,
    [],
    name='nextgen-handler',
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=True,
    upx_exclude=[],
    runtime_tmpdir=None,
    # Console build: --listen / --capture stream their output to the GUI.
    console=True,
    disable_windowed_traceback=False,
    argv_emulation=False,
    target_arch=None,
    codesign_identity=None,
    entitlements_file=None,
    icon=_icon,
)
