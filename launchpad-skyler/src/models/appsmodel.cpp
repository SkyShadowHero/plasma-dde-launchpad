// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "appsmodel.h"

#include "categoryutils.h"

#include <KApplicationTrader>
#include <KConfigGroup>
#include <KDesktopFile>
#include <KLocalizedString>
#include <KService>
#include <KServiceGroup>
#include <KSharedConfig>

#include <QCollator>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QStandardPaths>
#include <QSet>
#include <QTimer>
#include <functional>

#ifdef HAVE_ICU
#include <memory>
#include <unicode/translit.h>
#include <unicode/unistr.h>
#endif

Q_LOGGING_CATEGORY(logLaunchpadModels, "org.kde.plasma.launchpad.skyler.models")

static const char *kUsageConfig = "launchpad-usagerc";
static constexpr qint64 kRecentInstallationWindow = 3 * 24 * 3600; // 3 days

// Convert Chinese (and other Han) names to pinyin so alphabetical sorting and
// the A-Z section headers work like in the original launcher.
static QString transliterateName(const QString &text)
{
#ifdef HAVE_ICU
    UErrorCode status = U_ZERO_ERROR;
    std::unique_ptr<icu::Transliterator> translit(
        icu::Transliterator::createInstance("Han-Latin; Latin-ASCII", UTRANS_FORWARD, status));
    if (U_SUCCESS(status) && translit) {
        icu::UnicodeString value = icu::UnicodeString::fromUTF8(text.toUtf8().constData());
        translit->transliterate(value);
        std::string utf8;
        value.toUTF8String(utf8);
        QString result = QString::fromStdString(utf8);
        if (!result.trimmed().isEmpty())
            return result.simplified().toLower();
    }
#endif
    return text.toLower();
}

AppsModel &AppsModel::instance()
{
    static AppsModel self;
    return self;
}

AppsModel::AppsModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_ddeCategories = {
        {QStringLiteral("Internet"), 0},
        {QStringLiteral("Chat"), 1},
        {QStringLiteral("Music"), 2},
        {QStringLiteral("Video"), 3},
        {QStringLiteral("Graphics"), 4},
        {QStringLiteral("Game"), 5},
        {QStringLiteral("Office"), 6},
        {QStringLiteral("Reading"), 7},
        {QStringLiteral("Development"), 8},
        {QStringLiteral("System"), 9},
        {QStringLiteral("Others"), 10},
    };

    auto cfg = KSharedConfig::openConfig(kUsageConfig);
    const auto group = cfg->group(QStringLiteral("Usage"));
    auto readJsonMap = [&group](const char *key) {
        const QByteArray data = group.readEntry(QString::fromLatin1(key), QByteArray());
        const QJsonObject obj = QJsonDocument::fromJson(data).object();
        QVariantMap map;
        for (auto it = obj.constBegin(); it != obj.constEnd(); ++it)
            map.insert(it.key(), it.value().toVariant());
        return map;
    };
    const auto times = readJsonMap("installedTime");
    for (auto it = times.cbegin(); it != times.cend(); ++it)
        m_installTimes.insert(it.key(), it.value().toLongLong());
    const auto lastLaunched = readJsonMap("lastLaunchedTime");
    for (auto it = lastLaunched.cbegin(); it != lastLaunched.cend(); ++it)
        m_lastLaunchedTimes.insert(it.key(), it.value().toLongLong());
    const auto counts = readJsonMap("launchedTimes");
    for (auto it = counts.cbegin(); it != counts.cend(); ++it)
        m_launchedTimes.insert(it.key(), it.value().toInt());

    m_refreshTimer = new QTimer(this);
    m_refreshTimer->setSingleShot(true);
    m_refreshTimer->setInterval(300);
    connect(m_refreshTimer, &QTimer::timeout, this, [this]() { loadApplications(); });

    m_watcher = new QFileSystemWatcher(this);
    QStringList appDirs;
    for (const auto &loc : {QStandardPaths::ApplicationsLocation, QStandardPaths::GenericDataLocation}) {
        const QString base = QStandardPaths::writableLocation(loc);
        if (!base.isEmpty())
            appDirs << base + QStringLiteral("/applications");
        const auto paths = QStandardPaths::standardLocations(loc);
        for (const auto &p : paths)
            appDirs << p + QStringLiteral("/applications");
    }
    appDirs.removeDuplicates();
    QStringList existing;
    for (const auto &dir : std::as_const(appDirs)) {
        if (QDir(dir).exists())
            existing << dir;
    }
    if (!existing.isEmpty())
        m_watcher->addPaths(existing);
    connect(m_watcher, &QFileSystemWatcher::directoryChanged, m_refreshTimer, qOverload<>(&QTimer::start));
    connect(m_watcher, &QFileSystemWatcher::fileChanged, m_refreshTimer, qOverload<>(&QTimer::start));

    loadApplications();
    setReady(true);
}

QString AppsModel::normalizedDesktopId(const QString &sourceId) const
{
    QString id = sourceId.trimmed();
    if (id.endsWith(QStringLiteral(".desktop")))
        return id;
    return id + QStringLiteral(".desktop");
}

int AppsModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid())
        return 0;
    return m_entries.size();
}

QVariant AppsModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size())
        return {};

    const auto &entry = m_entries.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case NameRole:
        return entry.name;
    case DesktopIdRole:
        return entry.desktopId;
    case CategoriesRole:
        return entry.categories;
    case DDECategoryRole:
        return entry.ddeCategory;
    case IconNameRole:
    case Qt::DecorationRole:
        return entry.iconName;
    case GenericNameRole:
        return entry.genericName;
    case DescriptionRole:
        return entry.description;
    case InstalledTimeRole:
        return entry.installedTime;
    case LastLaunchedTimeRole:
        return entry.lastLaunchedTime;
    case LaunchedTimesRole:
        return entry.launchedTimes;
    case IsAutoStartRole:
        return entry.autoStart;
    case VendorRole:
        return entry.vendor;
    case RecentInstallationRole:
        return entry.recentInstallation;
    case TransliteratedRole:
        return entry.transliterated;
    case AllTransliteratedRole:
        return entry.allTransliterated;
    default:
        return {};
    }
}

QHash<int, QByteArray> AppsModel::roleNames() const
{
    return {
        {Qt::DisplayRole, QByteArrayLiteral("display")},
        {DesktopIdRole, QByteArrayLiteral("desktopId")},
        {CategoriesRole, QByteArrayLiteral("categories")},
        {DDECategoryRole, QByteArrayLiteral("category")},
        {IconNameRole, QByteArrayLiteral("iconName")},
        {NameRole, QByteArrayLiteral("name")},
        {RecentInstallationRole, QByteArrayLiteral("recentInstallation")},
        {InstalledTimeRole, QByteArrayLiteral("installedTime")},
        {LastLaunchedTimeRole, QByteArrayLiteral("lastLaunchedTime")},
        {LaunchedTimesRole, QByteArrayLiteral("launchedTimes")},
        {IsAutoStartRole, QByteArrayLiteral("autoStart")},
        {VendorRole, QByteArrayLiteral("vendor")},
        {GenericNameRole, QByteArrayLiteral("genericName")},
        {DescriptionRole, QByteArrayLiteral("description")},
        {TransliteratedRole, QByteArrayLiteral("transliterated")},
        {AllTransliteratedRole, QByteArrayLiteral("allTransliterated")},
    };
}

bool AppsModel::ready() const
{
    return m_ready;
}

void AppsModel::setReady(bool ready)
{
    if (m_ready == ready)
        return;
    m_ready = ready;
    Q_EMIT readyChanged(ready);
}

QVariantMap AppsModel::ddeCategories() const
{
    return m_ddeCategories;
}

QVariantList AppsModel::categoryList() const
{
    QVariantList out;
    out.reserve(m_plasmaCategories.size());
    for (int i = 0; i < m_plasmaCategories.size(); ++i) {
        QVariantMap item;
        item.insert(QStringLiteral("index"), i);
        item.insert(QStringLiteral("name"), m_plasmaCategories.at(i).name);
        item.insert(QStringLiteral("icon"), m_plasmaCategories.at(i).icon);
        item.insert(QStringLiteral("count"),
                    i < m_categoryCounts.size() ? m_categoryCounts.at(i) : 0);
        out.append(item);
    }
    return out;
}

QVariantList AppsModel::categoriesWithApps() const
{
    QVariantList out;
    for (int i = 0; i < m_plasmaCategories.size(); ++i) {
        if (i >= m_categoryCounts.size() || m_categoryCounts.at(i) <= 0)
            continue;
        QVariantMap item;
        item.insert(QStringLiteral("index"), i);
        item.insert(QStringLiteral("name"), m_plasmaCategories.at(i).name);
        item.insert(QStringLiteral("icon"), m_plasmaCategories.at(i).icon);
        item.insert(QStringLiteral("count"), m_categoryCounts.at(i));
        out.append(item);
    }
    return out;
}

QString AppsModel::categoryName(int index) const
{
    if (index >= 0 && index < m_plasmaCategories.size())
        return m_plasmaCategories.at(index).name;
    return i18n("Others");
}

QString AppsModel::categoryIcon(int index) const
{
    if (index >= 0 && index < m_plasmaCategories.size())
        return m_plasmaCategories.at(index).icon;
    return QString();
}

int AppsModel::categoryCount() const
{
    return m_plasmaCategories.size();
}

void AppsModel::setDdeCategories(const QVariantMap &categories)
{
    if (m_ddeCategories == categories)
        return;
    m_ddeCategories = categories;
    Q_EMIT ddeCategoriesChanged();
}

int AppsModel::indexFromDesktopId(const QString &desktopId) const
{
    const QString normalized = normalizedDesktopId(desktopId);
    for (int i = 0; i < m_entries.size(); ++i) {
        if (m_entries.at(i).desktopId == normalized)
            return i;
    }
    return -1;
}

bool AppsModel::isRecentInstallation(qint64 installedTime)
{
    if (installedTime <= 0)
        return false;
    const auto now = QDateTime::currentSecsSinceEpoch();
    return installedTime <= now && (now - installedTime) <= kRecentInstallationWindow;
}

void AppsModel::refresh()
{
    loadApplications();
}

void AppsModel::setExcludedAppIdList(const QStringList &ids)
{
    QStringList normalized;
    for (const auto &id : ids)
        normalized << normalizedDesktopId(id);
    if (m_excludedAppIdList == normalized)
        return;
    m_excludedAppIdList = normalized;
    loadApplications();
}

void AppsModel::recordLaunch(const QString &desktopId)
{
    const QString id = normalizedDesktopId(desktopId);
    m_launchedTimes[id] = m_launchedTimes.value(id) + 1;
    m_lastLaunchedTimes[id] = QDateTime::currentSecsSinceEpoch();
    saveUsage();
    const int row = indexFromDesktopId(id);
    if (row >= 0)
        Q_EMIT dataChanged(index(row), index(row), {LaunchedTimesRole, LastLaunchedTimeRole});
}

void AppsModel::loadUsage()
{
    // Usage counters are loaded in the constructor; nothing else to do here.
}

void AppsModel::saveUsage()
{
    auto cfg = KSharedConfig::openConfig(kUsageConfig);
    auto group = cfg->group(QStringLiteral("Usage"));
    QVariantMap installed, last, counts;
    for (auto it = m_installTimes.cbegin(); it != m_installTimes.cend(); ++it)
        installed.insert(it.key(), it.value());
    for (auto it = m_lastLaunchedTimes.cbegin(); it != m_lastLaunchedTimes.cend(); ++it)
        last.insert(it.key(), it.value());
    for (auto it = m_launchedTimes.cbegin(); it != m_launchedTimes.cend(); ++it)
        counts.insert(it.key(), it.value());
    group.writeEntry(QStringLiteral("installedTime"), QJsonDocument(QJsonObject::fromVariantMap(installed)).toJson(QJsonDocument::Compact));
    group.writeEntry(QStringLiteral("lastLaunchedTime"), QJsonDocument(QJsonObject::fromVariantMap(last)).toJson(QJsonDocument::Compact));
    group.writeEntry(QStringLiteral("launchedTimes"), QJsonDocument(QJsonObject::fromVariantMap(counts)).toJson(QJsonDocument::Compact));
    cfg->sync();
}

void AppsModel::setAutoStartState(const QString &desktopId, bool on)
{
    const QString normalized = normalizedDesktopId(desktopId);
    for (int row = 0; row < m_entries.size(); ++row) {
        if (m_entries[row].desktopId != normalized)
            continue;
        if (m_entries[row].autoStart == on)
            return;
        m_entries[row].autoStart = on;
        const QModelIndex idx = index(row, 0);
        Q_EMIT dataChanged(idx, idx, {IsAutoStartRole});
        return;
    }
}

void AppsModel::updateAutoStartFlags()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart");
    for (auto &entry : m_entries) {
        entry.autoStart = QFileInfo::exists(dir + QLatin1Char('/') + entry.desktopId);
    }
}

void AppsModel::loadApplications()
{
    const auto services = KApplicationTrader::query([](const KService::Ptr &service) {
        return service && !service->noDisplay() && !service->exec().isEmpty();
    });

    // Read the categories from Plasma's applications.menu the same way
    // Kicker's RootModel does: sorted top-level groups with children, keeping
    // their translated captions, icons and menu order.
    m_plasmaCategories.clear();
    QHash<QString, QList<int>> categoriesForDesktop;
    {
        QList<KServiceGroup::Ptr> topGroups;
        if (const KServiceGroup::Ptr root = KServiceGroup::root()) {
            const auto entries = root->entries(true, true, true, false);
            for (const auto &entry : entries) {
                if (!entry->isType(KST_KServiceGroup))
                    continue;
                KServiceGroup::Ptr group(static_cast<KServiceGroup *>(entry.data()));
                if (!group || !group->isValid() || group->noDisplay())
                    continue;
                // Kicker only lists top-level groups that actually contain
                // displayable services.
                if (group->childCount() <= 0)
                    continue;
                topGroups.append(group);
            }
        }
        for (int i = 0; i < topGroups.size(); ++i) {
            const auto &group = topGroups.at(i);
            m_plasmaCategories.append({group->caption(), group->icon()});
        }
        std::function<void(const KServiceGroup::Ptr &, int, QSet<QString> &, QSet<QString> &)> collect;
        collect = [this, &collect, &categoriesForDesktop](const KServiceGroup::Ptr &group,
                                                          int cat,
                                                          QSet<QString> &seenApps,
                                                          QSet<QString> &visitedGroups) {
            if (!group || !group->isValid())
                return;
            for (const auto &service : group->serviceEntries(KServiceGroup::ExcludeNoDisplay)) {
                const QString id = normalizedDesktopId(service->desktopEntryName());
                if (id.isEmpty() || seenApps.contains(id))
                    continue;
                seenApps.insert(id);
                categoriesForDesktop[id].append(cat);
            }
            for (const auto &sub : group->groupEntries(KServiceGroup::ExcludeNoDisplay)) {
                if (!sub || !sub->isValid())
                    continue;
                const QString path = sub->name();
                if (visitedGroups.contains(path))
                    continue;
                visitedGroups.insert(path);
                collect(sub, cat, seenApps, visitedGroups);
            }
        };
        for (int i = 0; i < topGroups.size(); ++i) {
            QSet<QString> seenApps;
            QSet<QString> visitedGroups;
            visitedGroups.insert(topGroups.at(i)->name());
            collect(topGroups.at(i), i, seenApps, visitedGroups);
        }
    }

    const qint64 now = QDateTime::currentSecsSinceEpoch();
    QList<AppEntry> result;
    result.reserve(services.size());
    for (const auto &service : services) {
        QString desktopId = normalizedDesktopId(service->desktopEntryName());
        if (m_excludedAppIdList.contains(desktopId))
            continue;

        AppEntry entry;
        entry.desktopId = desktopId;
        entry.name = service->name();
        if (entry.name.isEmpty())
            continue;
        entry.genericName = service->genericName();
        entry.description = service->comment();
        if (entry.description.isEmpty())
            entry.description = entry.genericName;
        entry.iconName = service->icon().isEmpty() ? QStringLiteral("application-x-desktop") : service->icon();
        entry.categories = service->categories();
        entry.plasmaCategories = categoriesForDesktop.value(desktopId);
        entry.ddeCategory = entry.plasmaCategories.isEmpty() ? -1 : entry.plasmaCategories.first();
        entry.transliterated = transliterateName(entry.name);
        entry.allTransliterated = entry.transliterated;

        const QString entryPath = service->entryPath();
        if (!entryPath.isEmpty() && QFileInfo::exists(entryPath)) {
            const QFileInfo fi(entryPath);
            qint64 installed = fi.birthTime().toSecsSinceEpoch();
            if (installed <= 0)
                installed = fi.lastModified().toSecsSinceEpoch();
            entry.installedTime = m_installTimes.value(desktopId, installed);
            if (!m_installTimes.contains(desktopId)) {
                m_installTimes.insert(desktopId, installed);
                saveUsage();
            }
            entry.recentInstallation = isRecentInstallation(entry.installedTime);
            KDesktopFile desktopFile(entryPath);
            entry.vendor = desktopFile.desktopGroup().readEntry(QStringLiteral("X-Deepin-Vendor"));
        }
        entry.lastLaunchedTime = m_lastLaunchedTimes.value(desktopId, 0);
        entry.launchedTimes = m_launchedTimes.value(desktopId, 0);
        const QString autoStartDir = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart");
        entry.autoStart = QFileInfo::exists(autoStartDir + QLatin1Char('/') + desktopId);
        result << entry;
    }

    QCollator collator;
    collator.setNumericMode(true);
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(result.begin(), result.end(), [&collator](const AppEntry &a, const AppEntry &b) {
        return collator.compare(a.name, b.name) < 0;
    });

    beginResetModel();
    m_entries = result;
    m_categoryCounts.fill(0, m_plasmaCategories.size());
    for (const auto &entry : m_entries) {
        for (int category : entry.plasmaCategories) {
            if (category >= 0 && category < m_categoryCounts.size())
                m_categoryCounts[category]++;
        }
    }
    endResetModel();
    Q_EMIT categoryListChanged();

    // Keep the file watcher alive when applications directories are recreated.
    QStringList watched = m_watcher->directories();
    if (watched.isEmpty()) {
        for (const auto &loc : {QStandardPaths::ApplicationsLocation, QStandardPaths::GenericDataLocation}) {
            const QString dir = QStandardPaths::writableLocation(loc) + QStringLiteral("/applications");
            if (QDir(dir).exists())
                m_watcher->addPath(dir);
        }
    }
    Q_UNUSED(now)
}
