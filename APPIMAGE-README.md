# NextGEN Handler — Linux AppImage

One file: `nextgen-handler-gui_0.1.0_amd64.AppImage`.

It contains the GUI **and** the frozen `nextgen-handler` binary. You do **not** need Python, `nextgen-handler.py`, or `install.sh`.

## First run

1. Make it executable:
   ```bash
   chmod +x nextgen-handler-gui_0.1.0_amd64.AppImage
   ```
2. Run it:
   ```bash
   ./nextgen-handler-gui_0.1.0_amd64.AppImage
   ```
3. In the window, click **Run Install** (under *Setup & Registration*).

That one click:
- copies the bundled handler to `~/.local/bin/nextgen-handler`,
- registers the `nextgen://` URL scheme,
- writes desktop/menu entries and config templates in `~/.config/nextgen/`
  (`apps.json`, `keys.json`, `settings.json`).

After that, `nextgen://play?url=...` and `nextgen://app/<id>` links work from the browser.

You can re-run **Run Install / Repair** any time to fix registration.

## Requirements / caveats

- **FUSE**: AppImages need `libfuse2` on most distributions. If it won't start, install that package, or extract and run manually:
  ```bash
  ./nextgen-handler-gui_0.1.0_amd64.AppImage --appimage-extract
  cd squashfs-root && ./AppRun
  ```
- **Hotkeys**: the listener reads `/dev/input/event*`. If the GUI says *"input devices NOT readable"*, add yourself to the input group and log out/in:
  ```bash
  sudo usermod -aG input $USER
  ```
- **Key remaps**: need `/dev/uinput` writable. The GUI shows whether it is. A typical udev rule:
  ```
  KERNEL=="uinput", GROUP="input", MODE="0660"
  ```
  then reload udev or reboot. Without it, hotkeys still work; remaps are disabled.
- `xdg-mime` is used when available, but the app writes `~/.config/mimeapps.list` directly if it isn't, so the scheme still registers.
- Focus/raising of the NextWEB window is best-effort and depends on your browser/desktop (Vivaldi PWA works best).

## Config files

```
~/.config/nextgen/settings.json   player, title argument
~/.config/nextgen/apps.json       nextgen://app/<id> commands
~/.config/nextgen/keys.json       hotkey bindings and remaps
```

Edit them in the GUI or by hand. Changes take effect on the next handler launch.

## Support

If `nextgen://` links don't open the handler, click **Run Install / Repair**, then allow the browser's one-time "open external application?" prompt.
