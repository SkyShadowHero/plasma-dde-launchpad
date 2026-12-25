# Plasma DDE Launchpad

A KDE Plasma 6 applet that ports the Deepin `dde-launchpad` (start menu /
application launcher) to Plasma, reproducing its full-screen and windowed
launcher layouts, category side bar, search, folders, drag-and-drop
arrangement and frequently-used / recently-installed views.

- Plugin ID: `org.kde.plasma.launchpad.skyler`
- Applet name: **DDE Launchpad**
- License: GPL-3.0-only
- Upstream project: <https://github.com/linuxdeepin/dde-launchpad>

## Features

- Full-screen launcher with a 4 × 8 icon grid, page indicator and Ctrl+wheel
  icon scaling.
- Windowed (610 × 480) launcher with category side bar, alphabet/category
  grouping, frequently used, recently installed and search result views.
- Application search with launch-count weighting; searches names, generic
  names and `.desktop` IDs.
- Folders: drag an app onto another app to create a folder, rename folders,
  move apps in and out, and open folders in popups.
- Drag-and-drop arrangement with persistent order per page and per folder
  (stored through KConfig, no DDE services required).
- Application context menu: Open, Move to Top, Send/Remove desktop,
  Send/Remove dock, Pin to Frequently Used, Don't Recommend, Remove,
  Add/Remove startup, Disable display scaling, Uninstall.
- Deepin `.dci` icons extracted into bundled PNG resources with dark-theme
  variants.
- Compatible D-Bus interface `org.deepin.dde.Launcher1` (falls back to
  `org.kde.plasma.launchpad.skyler` if the name is already taken).
- Config page with hide-on-deactivate, search by desktop ID and
  auto-recommend settings.

## Dependencies

Build-time (Qt6 / KF6 / Plasma 6):

- `cmake`, `extra-cmake-modules`, C++17 compiler
- Qt6: `Core`, `Gui`, `Qml`, `Quick`, `QuickControls2`, `Svg`, `DBus`,
  `Concurrent`, `LinguistTools`
- KF6: `I18n`, `Service`, `Config`, `KIO`, `IconThemes`, `KCMUtils`
- Plasma: `Plasma`, `PlasmaQuick`

Runtime: `plasma-workspace`, `libplasma`, `qt6-declarative`, `kirigami`,
`kservice`, `ki18n`, `kiconthemes`, `kio`, `kcmutils`, `kconfig`.

## Building

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build --parallel "$(nproc)"
```

## Installing

```bash
sudo cmake --install build
```

Or install into a local prefix without touching the system:

```bash
cmake -S . -B build -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build --parallel "$(nproc)"
cmake --install build
```

After installing, restart `plasmashell` (or log out and back in), then add
**DDE Launchpad** from *Add Widgets…* to a panel or desktop.
The default keyboard shortcut can be assigned in System Settings → Shortcuts.

Uninstall:

```bash
sudo cmake --build build --target uninstall
```

## Packaging

The repository follows the same packaging layout as `Animated-plasma-task`:

- `PKGBUILD` — Arch Linux (`tools/build-arch.sh` builds from the local tree)
- `plasma6-applets-dde-launchpad.spec` — Fedora/RPM (`tools/build-rpm.sh`)
- CPack DEB via `tools/build-deb.sh`
- `.github/workflows/build-packages.yml` — builds all three on tags

## Translations

Use `launchpad-skyler/Messages.sh` to refresh the `.pot` template and place
per-locale catalogs in `launchpad-skyler/po/<lang>/LC_MESSAGES/`.

The build does not compile catalogs: `CMakeLists.txt` installs the `*.mo`
files from `po/` as-is. After editing a `.po` file, regenerate the binary
catalog and commit it together with the `.po`:

```sh
cd launchpad-skyler/po/<lang>/LC_MESSAGES
msgfmt --check -o plasma_applet_org.kde.plasma.launchpad.skyler.mo \
    plasma_applet_org.kde.plasma.launchpad.skyler.po
```

## Credits

The QML structure and icon assets are ported from
[linuxdeepin/dde-launchpad](https://github.com/linuxdeepin/dde-launchpad),
Copyright UnionTech Software Technology Co., Ltd., licensed under
GPL-3.0-or-later. See `ATTRIBUTION.md` and `LICENSE`.
