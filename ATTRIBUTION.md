# Attribution

## Deepin DDE Launchpad (GPL-3.0-or-later)

This Plasma 6 applet is a port of the Deepin `dde-launchpad` project:

- Project: <https://github.com/linuxdeepin/dde-launchpad>
- Copyright: UnionTech Software Technology Co., Ltd. and contributors
- License: GNU General Public License v3.0 or later (GPL-3.0-or-later)

The following parts are derived from upstream `dde-launchpad`:

- QML layout and interaction structure of the full-screen and windowed
  launchers (`qml/FullscreenFrame.qml`, `qml/windowed/WindowedFrame.qml`,
  folder popup, side bar, bottom bar, search and analysis views, etc.)
- `categoryutils` mapping of desktop categories
- `blurhash` encoder/decoder and the `image://blurhash/...` image provider
- `inputeventitem` input-method event forwarding
- `debughelper` debug hooks
- Icon assets extracted from upstream `.dci` icon files under
  `launchpad-skyler/icons/`

The original `LICENSE` text is included in this repository as `LICENSE`.

## KDE Plasma 6 port

- Plugin ID: `org.kde.plasma.launchpad.skyler`
- Port author: SkyShadowHero <a1233456333@163.com>
- License: GPL-3.0-only (compatible with the GPL-3.0-or-later upstream)

The DDE-specific runtime pieces were replaced with native KDE Frameworks APIs:

- `dde-apps` application model → `KApplicationTrader` / `KService` scanning
- DDE desktop integration / D-Bus calls → `KIO::ApplicationLauncherJob`,
  `KIO::CommandLauncherJob`, `KSharedConfig`, `QStandardPaths`,
  `QFileSystemWatcher`
- DDE shell windowing (DTK, DLayerShell, DciIcon, Palette, SearchEdit, Menu)
  → Plasma `PlasmoidItem`, `PlasmaCore.PopupPlasmaWindow`, `Kirigami`,
  `PlasmaComponents3` plus a small `launchpad.compat` compatibility QML module
- DDE folder/page arrangement → `ItemArrangementProxyModel` backed by KConfig
  JSON storage

## Third-party build dependencies

The code links against Qt 6, KDE Frameworks 6 and Plasma 6 libraries under
their respective licenses; no third-party source is vendored in this
repository other than the GPL-3.0-or-later code and icon assets noted above.
