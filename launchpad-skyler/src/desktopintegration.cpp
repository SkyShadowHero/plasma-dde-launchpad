// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "desktopintegration.h"

#include "appsmodel.h"
#include "blurhash.hpp"
#include "blurhashimageprovider.h"
#include "iconproviders.h"

#include <KConfigGroup>
#include <KLocalizedString>
#include <KDesktopFile>
#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KService>
#include <KSharedConfig>

#include <algorithm>

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDir>
#include <QDesktopServices>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QLoggingCategory>
#include <QProcess>
#include <QScreen>
#include <QStandardPaths>
#include <QUrl>

Q_LOGGING_CATEGORY(logIntegration, "org.kde.plasma.launchpad.skyler.integration")

static const char *kIntegrationConfig = "launchpad-integrationrc";
static const char *kAppletsConfig = "plasma-org.kde.plasma.desktop-appletsrc";
static const QString kLauncherIconProvider = QStringLiteral("launchpad-icon");

static QString chopDesktopSuffix(const QString &id)
{
    return id.endsWith(QLatin1String(".desktop")) ? id.left(id.size() - 8) : id;
}

// Plasma's task manager (and its icon-only/skyler variants) stores pinned apps
// as a StringList in [Containments][<panel>][Applets][<applet>][Configuration][General].
static bool isTaskManagerPlugin(const QString &plugin)
{
    return plugin == QStringLiteral("org.kde.plasma.taskmanager")
        || plugin == QStringLiteral("org.kde.plasma.taskmanager.skyler")
        || plugin == QStringLiteral("org.kde.plasma.icontasks")
        || plugin == QStringLiteral("org.kde.plasma.icontasks.skyler");
}

// ShellCorona opens this file with KConfig::SimpleConfig, which is a different
// KSharedConfig instance from the one we get with the default flags. The two
// caches do not talk to each other, so always re-read from disk before working
// with the applet config (the shell writes it through the scripting API).
static KSharedConfig::Ptr appletsConfig()
{
    auto config = KSharedConfig::openConfig(QString::fromLatin1(kAppletsConfig));
    config->reparseConfiguration();
    return config;
}

static QList<KConfigGroup> taskManagerLauncherGroups(const KSharedConfig::Ptr &config)
{
    QList<KConfigGroup> groups;
    const KConfigGroup containments = config->group(QStringLiteral("Containments"));
    for (const QString &containmentId : containments.groupList()) {
        const KConfigGroup applets = containments.group(containmentId).group(QStringLiteral("Applets"));
        for (const QString &appletId : applets.groupList()) {
            const KConfigGroup applet = applets.group(appletId);
            if (isTaskManagerPlugin(applet.readEntry(QStringLiteral("plugin"), QString())))
                groups.append(applet.group(QStringLiteral("Configuration")).group(QStringLiteral("General")));
        }
    }
    return groups;
}

static QStringList launcherIdsFor(const QString &normalizedDesktopId)
{
    return {QStringLiteral("applications:") + normalizedDesktopId,
            QStringLiteral("application://") + normalizedDesktopId};
}

static QString jsQuote(const QString &value)
{
    QString escaped = value;
    escaped.replace(QLatin1Char('\\'), QStringLiteral("\\\\"));
    escaped.replace(QLatin1Char('\''), QStringLiteral("\\'"));
    escaped.replace(QLatin1Char('\n'), QStringLiteral("\\n"));
    return QLatin1Char('\'') + escaped + QLatin1Char('\'');
}

static QString jsArray(const QStringList &values)
{
    QStringList quoted;
    quoted.reserve(values.size());
    for (const QString &value : values)
        quoted.append(jsQuote(value));
    return QLatin1Char('[') + quoted.join(QLatin1Char(',')) + QLatin1Char(']');
}

// Writing the config file from this process is not enough: ShellCorona opens
// plasma-org.kde.plasma.desktop-appletsrc with KConfig::SimpleConfig, so its
// in-memory copy stays stale and reloadConfig() only re-broadcasts old values.
// Let the shell write through its own scripting API instead: Widget::writeConfig()
// updates both the applet's KConfigGroup and its KConfigLoader (emitting
// configChanged -> Plasmoid.configuration -> TasksModel.launchers), while
// reloadConfig() calls Applet::restore() and requests a config sync. That makes
// the icon appear immediately without restarting plasmashell.
static void updateTaskManagerLaunchers(const QStringList &removeIds, const QString &addId)
{
    const QString script = QStringLiteral(
        "var types = ['org.kde.plasma.taskmanager', 'org.kde.plasma.taskmanager.skyler',"
        " 'org.kde.plasma.icontasks', 'org.kde.plasma.icontasks.skyler'];\n"
        "var removes = %1;\n"
        "var add = %2;\n"
        "var ps = panels();\n"
        "var n = 0;\n"
        "for (var i = 0; i < ps.length; ++i) {\n"
        "  for (var t = 0; t < types.length; ++t) {\n"
        "    var ws = ps[i].widgets(types[t]);\n"
        "    for (var j = 0; j < ws.length; ++j) {\n"
        "      var w = ws[j];\n"
        "      w.currentConfigGroup = ['General'];\n"
        "      var raw = String(w.readConfig('launchers') || '');\n"
        "      var parts = raw.length ? raw.split(',') : [];\n"
        "      var out = [];\n"
        "      for (var k = 0; k < parts.length; ++k) {\n"
        "        var s = parts[k];\n"
        "        if (s.length && removes.indexOf(s) < 0 && out.indexOf(s) < 0) out.push(s);\n"
        "      }\n"
        "      if (add.length && out.indexOf(add) < 0) out.push(add);\n"
        "      w.writeConfig('launchers', out);\n"
        "      w.reloadConfig();\n"
        "      ++n;\n"
        "    }\n"
        "  }\n"
        "}\n"
        "print('launchpad: updated ' + n + ' task manager applets');\n")
        .arg(jsArray(removeIds), addId.isEmpty() ? QStringLiteral("''") : jsQuote(addId));

    // The applet runs inside plasmashell itself, so a synchronous D-Bus call
    // would deadlock on the shell's own main thread. asyncCall() avoids that.
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.plasmashell"),
                                                          QStringLiteral("/PlasmaShell"),
                                                          QStringLiteral("org.kde.PlasmaShell"),
                                                          QStringLiteral("evaluateScript"));
    message << script;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message));
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
                     [](QDBusPendingCallWatcher *self) {
                         if (self->isError())
                             qCWarning(logIntegration) << "Failed to update task manager applets:" << self->error().message();
                         else
                             qCDebug(logIntegration) << "Task manager launcher update script result:" << self->reply().arguments().value(0).toString();
                         self->deleteLater();
                     });
}

DesktopIntegration &DesktopIntegration::instance()
{
    static DesktopIntegration self;
    return self;
}

DesktopIntegration *DesktopIntegration::create(QQmlEngine *qmlEngine, QJSEngine *jsEngine)
{
    Q_UNUSED(jsEngine)
    auto *self = &instance();
    QQmlEngine::setObjectOwnership(self, QQmlEngine::CppOwnership);
    if (qmlEngine && !qmlEngine->imageProvider(kLauncherIconProvider)) {
        qmlEngine->addImageProvider(kLauncherIconProvider, new LauncherIconProvider);
        qmlEngine->addImageProvider(QStringLiteral("folder-icon"), new LauncherFolderIconProvider);
        qmlEngine->addImageProvider(QStringLiteral("blurhash"), new BlurhashImageProvider);
    }
    return self;
}

DesktopIntegration::DesktopIntegration(QObject *parent)
    : QObject(parent)
{
    m_iconScaleFactor = KSharedConfig::openConfig()->group(QStringLiteral("General"))
                            .readEntry(QStringLiteral("iconScaleFactor"), 1.0);
    updateBlurhash();
}

QString DesktopIntegration::currentDE()
{
    return qEnvironmentVariable("XDG_CURRENT_DESKTOP", QStringLiteral("KDE"));
}

bool DesktopIntegration::isTreeLand()
{
    // DDE's Treeland compositor equivalent on Plasma is Wayland.
    return QGuiApplication::platformName() == QStringLiteral("wayland");
}

void DesktopIntegration::openSystemSettings()
{
    // Plasma 6 ships /usr/bin/systemsettings and org.kde.systemsettings.desktop.
    KService::Ptr service = KService::serviceByDesktopName(QStringLiteral("org.kde.systemsettings"));
    if (service) {
        auto *job = new KIO::ApplicationLauncherJob(service);
        job->start();
        return;
    }
    if (!QProcess::startDetached(QStringLiteral("systemsettings"), {}))
        QProcess::startDetached(QStringLiteral("systemsettings5"), {});
}

void DesktopIntegration::launchByDesktopId(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    KService::Ptr service = KService::serviceByDesktopName(chopDesktopSuffix(normalized));
    if (!service) {
        qCWarning(logIntegration) << "No service found for" << normalized;
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(service);
    job->start();
    AppsModel::instance().recordLaunch(normalized);
}

void DesktopIntegration::editDesktopFile(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    if (normalized.startsWith(QStringLiteral("internal/")))
        return;
    KService::Ptr service = KService::serviceByDesktopName(chopDesktopSuffix(normalized));
    QString path = service ? service->entryPath() : QString();
    if (path.isEmpty())
        path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, normalized);
    if (path.isEmpty() || !QFileInfo::exists(path))
        return;

    // System-wide desktop files are normally read-only. Copy the entry to the
    // per-user applications directory (which overrides the system one) so the
    // editor can actually save the changes.
    const QFileInfo fi(path);
    if (!fi.isWritable()) {
        const QString localDir = QStandardPaths::writableLocation(QStandardPaths::ApplicationsLocation);
        if (!localDir.isEmpty()) {
            QDir().mkpath(localDir);
            const QString localPath = localDir + QLatin1Char('/') + normalized;
            if (!QFileInfo::exists(localPath))
                QFile::copy(path, localPath);
            if (QFileInfo::exists(localPath))
                path = localPath;
        }
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

QString DesktopIntegration::environmentVariable(const QString &env)
{
    return qEnvironmentVariable(env.toUtf8().constData());
}

double DesktopIntegration::disableScale(const QString &desktopId)
{
    return KSharedConfig::openConfig(kIntegrationConfig)->group(QStringLiteral("DisableScale"))
        .readEntry(desktopId, 0.0);
}

void DesktopIntegration::setDisableScale(const QString &desktopId, double disableScale)
{
    auto group = KSharedConfig::openConfig(kIntegrationConfig)->group(QStringLiteral("DisableScale"));
    if (disableScale <= 0)
        group.deleteEntry(desktopId);
    else
        group.writeEntry(desktopId, disableScale);
    KSharedConfig::openConfig(kIntegrationConfig)->sync();
}

void DesktopIntegration::showFolder(int location)
{
    const QStandardPaths::StandardLocation loc = static_cast<QStandardPaths::StandardLocation>(location);
    const QString path = QStandardPaths::writableLocation(loc);
    if (path.isEmpty())
        return;
    // Launch Dolphin through KIO like any other application entry. Calling
    // QDesktopServices from plasmashell often fails silently under Wayland
    // (no default file manager handler in the shell environment).
    KService::Ptr service = KService::serviceByDesktopName(QStringLiteral("org.kde.dolphin"));
    if (!service)
        service = KService::serviceByDesktopName(QStringLiteral("dolphin"));
    if (service) {
        if (!QFileInfo::exists(path))
            QDir().mkpath(path);
        auto *job = new KIO::ApplicationLauncherJob(service);
        job->setUrls({QUrl::fromLocalFile(path)});
        job->start();
        return;
    }
    if (!QProcess::startDetached(QStringLiteral("dolphin"), {path}))
        if (!QProcess::startDetached(QStringLiteral("xdg-open"), {path}))
            QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void DesktopIntegration::showUrl(const QString &url)
{
    if (url.isEmpty())
        return;
    const QUrl target = QUrl(url);
    if (!QProcess::startDetached(QStringLiteral("kioclient6"), {QStringLiteral("exec"), url}))
        if (!QProcess::startDetached(QStringLiteral("kioclient5"), {QStringLiteral("exec"), url}))
            if (!QProcess::startDetached(QStringLiteral("kioclient"), {QStringLiteral("exec"), url}))
                QDesktopServices::openUrl(target);
}

bool DesktopIntegration::appIsCompulsoryForDesktop(const QString &desktopId)
{
    Q_UNUSED(desktopId)
    return false;
}

bool DesktopIntegration::appIsDummyPackage(const QString &desktopId)
{
    Q_UNUSED(desktopId)
    return false;
}

Qt::ArrowType DesktopIntegration::dockPosition() const
{
    return m_dockPosition;
}

void DesktopIntegration::setDockPosition(Qt::ArrowType position)
{
    if (m_dockPosition == position)
        return;
    m_dockPosition = position;
    Q_EMIT dockPositionChanged();
}

QRect DesktopIntegration::dockGeometry() const
{
    return m_dockGeometry;
}

void DesktopIntegration::setDockGeometry(const QRect &geometry)
{
    if (m_dockGeometry == geometry)
        return;
    m_dockGeometry = geometry;
    Q_EMIT dockGeometryChanged();
    Q_EMIT dockSpacingChanged();
}

uint DesktopIntegration::dockSpacing() const
{
    return m_dockPosition == Qt::UpArrow || m_dockPosition == Qt::DownArrow
         ? static_cast<uint>(m_dockGeometry.height())
         : static_cast<uint>(m_dockGeometry.width());
}

QString DesktopIntegration::wallpaperPath() const
{
    // Read the Plasma desktop containment wallpaper from plasma-org.kde.plasma.desktop-appletsrc.
    const QString configFile = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
                             + QStringLiteral("/plasma-org.kde.plasma.desktop-appletsrc");
    KDesktopFile desktopFile(configFile);
    const auto groups = desktopFile.groupList();
    for (const auto &groupName : groups) {
        if (!groupName.startsWith(QStringLiteral("Containments")))
            continue;
        const KConfigGroup group(&desktopFile, groupName);
        if (group.readEntry(QStringLiteral("pluginName")) != QStringLiteral("org.kde.image"))
            continue;
        const KConfigGroup wallpaper = group.group(QStringLiteral("Wallpaper"));
        const QString plugin = wallpaper.readEntry(QStringLiteral("pluginName"));
        const KConfigGroup pluginGroup = wallpaper.group(QStringLiteral("Image-") + plugin + QStringLiteral("-0"))
                                            .isValid()
                                            ? wallpaper.group(QStringLiteral("Image-") + plugin + QStringLiteral("-0"))
                                            : wallpaper.group(QStringLiteral("Image"));
        const QString url = pluginGroup.readEntry(QStringLiteral("CurrentWallpaper"));
        if (url.startsWith(QStringLiteral("file://")))
            return QUrl(url).toLocalFile();
        if (!url.isEmpty() && QFileInfo::exists(url))
            return url;
    }
    return {};
}

void DesktopIntegration::updateBlurhash()
{
    const QString path = wallpaperPath();
    if (path.isEmpty() || !QFileInfo::exists(path)) {
        m_backgroundUrl.clear();
        Q_EMIT backgroundUrlChanged();
        return;
    }
    QImage image(path);
    if (image.isNull()) {
        m_backgroundUrl.clear();
        Q_EMIT backgroundUrlChanged();
        return;
    }
    image = image.convertToFormat(QImage::Format_RGB888).scaled(32, 32, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    const std::string hash = blurhash::encode(reinterpret_cast<const unsigned char *>(image.constBits()),
                                              image.width(), image.height(), 4, 3);
    m_backgroundUrl = QStringLiteral("image://blurhash/") + QString::fromStdString(hash);
    Q_EMIT backgroundUrlChanged();
}

void DesktopIntegration::refreshBackground()
{
    updateBlurhash();
}

QString DesktopIntegration::backgroundUrl() const
{
    return m_backgroundUrl;
}

bool DesktopIntegration::isDockedApp(const QString &desktopId) const
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    const QStringList ids = launcherIdsFor(normalized);
    const auto groups = taskManagerLauncherGroups(appletsConfig());
    for (const KConfigGroup &group : groups) {
        const QStringList launchers = group.readEntry(QStringLiteral("launchers"), QStringList());
        if (std::any_of(ids.cbegin(), ids.cend(), [&launchers](const QString &id) { return launchers.contains(id); }))
            return true;
    }
    // Without a task manager applet there is nothing to pin to; keep the
    // legacy private catalog so the menu still reflects the user's choice.
    if (!groups.isEmpty())
        return false;
    return KSharedConfig::openConfig(kIntegrationConfig)->group(QStringLiteral("Dock"))
        .readEntry(QStringLiteral("docked"), QStringList())
        .contains(normalized);
}

void DesktopIntegration::sendToDock(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);

    // Mirror into our own catalog as well, so the state survives on setups
    // where the panel has no task manager applet.
    auto config = KSharedConfig::openConfig(kIntegrationConfig);
    auto ownGroup = config->group(QStringLiteral("Dock"));
    QStringList ownList = ownGroup.readEntry(QStringLiteral("docked"), QStringList());
    if (!ownList.contains(normalized))
        ownList.append(normalized);
    ownGroup.writeEntry(QStringLiteral("docked"), ownList);
    config->sync();

    // "internal/" entries are launcher folders, not desktop applications.
    if (normalized.startsWith(QStringLiteral("internal/")))
        return;

    auto plasmaConfig = appletsConfig();
    const auto groups = taskManagerLauncherGroups(plasmaConfig);
    if (groups.isEmpty()) {
        qCWarning(logIntegration) << "No task manager applet found in" << kAppletsConfig;
        return;
    }
    const QString launcher = QStringLiteral("applications:") + normalized;
    for (KConfigGroup group : groups) {
        QStringList launchers = group.readEntry(QStringLiteral("launchers"), QStringList());
        if (!launchers.contains(launcher))
            launchers.append(launcher);
        // Notify makes plasmashell's KConfigWatcher reload the applet config,
        // which is what actually adds the icon to the panel.
        group.writeEntry(QStringLiteral("launchers"), launchers, KConfigBase::Notify);
    }
    plasmaConfig->sync();
    // Normalize the legacy "application://" spelling while adding the new entry.
    updateTaskManagerLaunchers(QStringList{QStringLiteral("application://") + normalized}, launcher);
}

void DesktopIntegration::removeFromDock(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);

    auto config = KSharedConfig::openConfig(kIntegrationConfig);
    auto ownGroup = config->group(QStringLiteral("Dock"));
    QStringList ownList = ownGroup.readEntry(QStringLiteral("docked"), QStringList());
    ownList.removeAll(normalized);
    ownGroup.writeEntry(QStringLiteral("docked"), ownList);
    config->sync();

    if (normalized.startsWith(QStringLiteral("internal/")))
        return;

    auto plasmaConfig = appletsConfig();
    const auto groups = taskManagerLauncherGroups(plasmaConfig);
    const QStringList ids = launcherIdsFor(normalized);
    for (KConfigGroup group : groups) {
        QStringList launchers = group.readEntry(QStringLiteral("launchers"), QStringList());
        for (const QString &id : ids)
            launchers.removeAll(id);
        group.writeEntry(QStringLiteral("launchers"), launchers, KConfigBase::Notify);
    }
    plasmaConfig->sync();
    if (!groups.isEmpty())
        updateTaskManagerLaunchers(ids, QString());
}

bool DesktopIntegration::isOnDesktop(const QString &desktopId) const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    return QFileInfo::exists(dir + QLatin1Char('/') + AppsModel::instance().normalizedDesktopId(desktopId));
}

void DesktopIntegration::sendToDesktop(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    KService::Ptr service = KService::serviceByDesktopName(chopDesktopSuffix(normalized));
    if (!service || service->entryPath().isEmpty())
        return;
    const QString dest = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation)
                       + QLatin1Char('/') + normalized;
    QFile::copy(service->entryPath(), dest);
}

void DesktopIntegration::removeFromDesktop(const QString &desktopId)
{
    const QString dest = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation)
                       + QLatin1Char('/') + AppsModel::instance().normalizedDesktopId(desktopId);
    QFile::remove(dest);
}

bool DesktopIntegration::isAutoStart(const QString &desktopId) const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart");
    return QFileInfo::exists(dir + QLatin1Char('/') + AppsModel::instance().normalizedDesktopId(desktopId));
}

void DesktopIntegration::setAutoStart(const QString &desktopId, bool on)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart");
    QDir().mkpath(dir);
    const QString dest = dir + QLatin1Char('/') + normalized;
    if (on) {
        KService::Ptr service = KService::serviceByDesktopName(chopDesktopSuffix(normalized));
        if (service && !service->entryPath().isEmpty()) {
            if (QFileInfo::exists(dest))
                QFile::remove(dest);
            if (!QFile::copy(service->entryPath(), dest))
                qCWarning(logIntegration) << "Could not copy autostart entry" << service->entryPath() << "to" << dest;
        }
    } else {
        QFile::remove(dest);
    }
    // Keep the model's cached flag in sync so the startup emblem and the
    // context menu update immediately without waiting for a file watcher.
    AppsModel::instance().setAutoStartState(normalized, on);
}

bool DesktopIntegration::shouldSkipConfirmUninstallDialog(const QString &desktopId) const
{
    Q_UNUSED(desktopId)
    return false;
}

void DesktopIntegration::uninstallApp(const QString &desktopId)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(desktopId);
    if (QProcess::execute(QStringLiteral("pkcon"), {QStringLiteral("remove"), QStringLiteral("-y"),
                                                     QStringLiteral("desktop-file:"), normalized}) == 0) {
        AppsModel::instance().refresh();
    } else {
        qCWarning(logIntegration) << "PackageKit uninstall failed for" << normalized;
    }
}

double DesktopIntegration::scaleFactor() const
{
    auto *screen = QGuiApplication::primaryScreen();
    return screen ? screen->devicePixelRatio() : 1.0;
}

qreal DesktopIntegration::opacity() const
{
    return 0.6;
}

qreal DesktopIntegration::iconScaleFactor() const
{
    return m_iconScaleFactor;
}

void DesktopIntegration::setIconScaleFactor(qreal factor)
{
    factor = qBound(0.5, factor, 1.0);
    if (qFuzzyCompare(m_iconScaleFactor, factor))
        return;
    m_iconScaleFactor = factor;
    KSharedConfig::openConfig()->group(QStringLiteral("General"))
        .writeEntry(QStringLiteral("iconScaleFactor"), factor);
    Q_EMIT iconScaleFactorChanged();
}
