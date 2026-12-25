# Plasma DDE 启动器

将 Deepin 的 `dde-launchpad`（启动器 / 开始菜单）移植到 KDE Plasma 6 的
 plasmoid，复刻全屏与窗口两种启动器布局、分类侧边栏、搜索、文件夹、拖拽
 排序以及「常用应用」「最近安装」等视图。

- 插件 ID：`org.kde.plasma.launchpad.skyler`
- 小部件名称：**DDE Launchpad**
- 许可证：GPL-3.0-only
- 上游项目：<https://github.com/linuxdeepin/dde-launchpad>

## 功能

- 全屏启动器：4 × 8 图标网格、分页指示器、Ctrl + 滚轮缩放图标。
- 窗口模式（610 × 480）启动器：分类侧边栏、按字母/分类分组、常用应用、
  最近安装与搜索结果视图。
- 应用搜索：按名称、GenericName 与 `.desktop` ID 搜索，并按启动次数加权。
- 文件夹：应用拖到另一个应用上创建文件夹，支持重命名、移入移出与弹窗打开。
- 拖拽排序：按页、按文件夹持久化排列顺序（通过 KConfig 保存，不依赖 DDE 服务）。
- 应用右键菜单：打开、置顶、发送/移除桌面、发送/移除任务栏、固定到常用应用、
  不再推荐、移除、添加/移除自启动、禁用显示缩放、卸载。
- 从上游 `.dci` 图标提取的 PNG 资源，包含深色主题变体。
- 兼容 D-Bus 接口 `org.deepin.dde.Launcher1`（若名称被占用则回退为
  `org.kde.plasma.launchpad.skyler`）。
- 配置页：失焦隐藏、按 desktop ID 搜索、自动推荐等选项。

## 依赖

构建依赖（Qt6 / KF6 / Plasma 6）：

- `cmake`、`extra-cmake-modules`、支持 C++17 的编译器
- Qt6：`Core`、`Gui`、`Qml`、`Quick`、`QuickControls2`、`Svg`、`DBus`、
  `Concurrent`、`LinguistTools`
- KF6：`I18n`、`Service`、`Config`、`KIO`、`IconThemes`、`KCMUtils`
- Plasma：`Plasma`、`PlasmaQuick`

运行时：`plasma-workspace`、`libplasma`、`qt6-declarative`、`kirigami`、
`kservice`、`ki18n`、`kiconthemes`、`kio`、`kcmutils`、`kconfig`。

## 构建

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build --parallel "$(nproc)"
```

## 安装

```bash
sudo cmake --install build
```

或者安装到用户本地前缀：

```bash
cmake -S . -B build -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build --parallel "$(nproc)"
cmake --install build
```

安装完成后重启 `plasmashell`（或重新登录），在「添加小部件…」中添加
**DDE Launchpad** 到面板或桌面。快捷键可在
系统设置 → 快捷键 中自行绑定。

卸载：

```bash
sudo cmake --build build --target uninstall
```

## 打包

仓库结构与 `Animated-plasma-task` 保持一致：

- `PKGBUILD` — Arch Linux（`tools/build-arch.sh` 从本地目录构建）
- `plasma6-applets-dde-launchpad.spec` — Fedora/RPM（`tools/build-rpm.sh`）
- `tools/build-deb.sh` — CPack 生成 .deb
- `.github/workflows/build-packages.yml` — 推送 tag 时构建并上传三种包

## 翻译

使用 `launchpad-skyler/Messages.sh` 更新 `.pot` 模板，翻译文件放在
`launchpad-skyler/po/<lang>/LC_MESSAGES/`。

构建过程不会编译翻译目录：`CMakeLists.txt` 直接安装 `po/` 下已有的 `*.mo`。
因此修改 `.po` 后必须重新生成二进制目录并一起提交：

```sh
cd launchpad-skyler/po/<lang>/LC_MESSAGES
msgfmt --check -o plasma_applet_org.kde.plasma.launchpad.skyler.mo \
    plasma_applet_org.kde.plasma.launchpad.skyler.po
```

## 致谢

QML 结构与图标资源移植自
[linuxdeepin/dde-launchpad](https://github.com/linuxdeepin/dde-launchpad)，
版权所有 UnionTech Software Technology Co., Ltd.，采用 GPL-3.0-or-later。
详见 `ATTRIBUTION.md` 与 `LICENSE`。
