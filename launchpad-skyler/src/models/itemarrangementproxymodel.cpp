// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "itemarrangementproxymodel.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QSet>
#include <QTimer>

Q_LOGGING_CATEGORY(logArrangement, "org.kde.plasma.launchpad.skyler.arrangement")

static const char *kArrangementConfig = "launchpad-arrangementrc";
static const QString kInternalFolderPrefix = QStringLiteral("internal/folders/");

ItemArrangementProxyModel &ItemArrangementProxyModel::instance()
{
    static ItemArrangementProxyModel self;
    return self;
}

ItemArrangementProxyModel::ItemArrangementProxyModel(QObject *parent)
    : QAbstractListModel(parent)
{
    load();
    connect(&AppsModel::instance(), &QAbstractItemModel::modelReset,
            this, &ItemArrangementProxyModel::syncWithApps);
    QTimer::singleShot(0, this, [this]() { syncWithApps(); });
}

QString ItemArrangementProxyModel::folderKey(const QString &itemId) const
{
    if (!itemId.startsWith(kInternalFolderPrefix))
        return QString();
    return itemId.mid(kInternalFolderPrefix.size());
}

int ItemArrangementProxyModel::folderIndex(int folderId) const
{
    for (int i = 0; i < m_folders.size(); ++i) {
        if (m_folders.at(i).id == folderId)
            return i;
    }
    return -1;
}

QList<QStringList> &ItemArrangementProxyModel::pagesForFolder(int folderId)
{
    if (folderId == 0)
        return m_topPages;
    const int idx = folderIndex(folderId);
    if (idx >= 0)
        return m_folders[idx].pages;
    static QList<QStringList> empty;
    return empty;
}

const QList<QStringList> &ItemArrangementProxyModel::pagesForFolder(int folderId) const
{
    if (folderId == 0)
        return m_topPages;
    const int idx = folderIndex(folderId);
    if (idx >= 0)
        return m_folders.at(idx).pages;
    static const QList<QStringList> empty;
    return empty;
}

void ItemArrangementProxyModel::normalizePages(QList<QStringList> &pages)
{
    if (pages.isEmpty())
        pages.append(QStringList());
    for (auto &page : pages) {
        while (page.size() > kMaxItemsPerPage) {
            QStringList overflow = page.mid(kMaxItemsPerPage);
            page = page.mid(0, kMaxItemsPerPage);
            pages.append(overflow);
        }
    }
    // Remove trailing empty pages, always keep at least one page.
    while (pages.size() > 1 && pages.last().isEmpty())
        pages.removeLast();
}

static QJsonArray pagesToJson(const QList<QStringList> &pages)
{
    QJsonArray arr;
    for (const auto &page : pages) {
        QJsonArray row;
        for (const auto &item : page)
            row.append(item);
        arr.append(row);
    }
    return arr;
}

static QList<QStringList> pagesFromJson(const QJsonArray &arr)
{
    QList<QStringList> pages;
    for (const auto &v : arr) {
        QStringList row;
        for (const auto &item : v.toArray())
            row.append(item.toString());
        pages.append(row);
    }
    return pages;
}

void ItemArrangementProxyModel::load()
{
    m_loading = true;
    const auto cfg = KSharedConfig::openConfig(kArrangementConfig);
    const auto group = cfg->group(QStringLiteral("Arrangement"));
    const QByteArray topJson = group.readEntry(QStringLiteral("topPages"), QByteArray());
    if (!topJson.isEmpty()) {
        const auto doc = QJsonDocument::fromJson(topJson);
        m_topPages = pagesFromJson(doc.array());
    }
    if (m_topPages.isEmpty())
        m_topPages.append(QStringList());

    const QByteArray foldersJson = group.readEntry(QStringLiteral("folders"), QByteArray());
    if (!foldersJson.isEmpty()) {
        const auto doc = QJsonDocument::fromJson(foldersJson);
        const auto arr = doc.array();
        for (const auto &v : arr) {
            const auto obj = v.toObject();
            Folder folder;
            folder.id = obj.value(QStringLiteral("id")).toInt();
            folder.name = obj.value(QStringLiteral("name")).toString();
            folder.pages = pagesFromJson(obj.value(QStringLiteral("pages")).toArray());
            normalizePages(folder.pages);
            m_nextFolderId = qMax(m_nextFolderId, folder.id + 1);
            m_folders.append(folder);
        }
    }
    normalizePages(m_topPages);
    m_loading = false;
}

void ItemArrangementProxyModel::save()
{
    if (m_loading)
        return;
    auto cfg = KSharedConfig::openConfig(kArrangementConfig);
    auto group = cfg->group(QStringLiteral("Arrangement"));
    group.writeEntry(QStringLiteral("topPages"), QJsonDocument(pagesToJson(m_topPages)).toJson(QJsonDocument::Compact));
    QJsonArray foldersArray;
    for (const auto &folder : m_folders) {
        QJsonObject obj;
        obj.insert(QStringLiteral("id"), folder.id);
        obj.insert(QStringLiteral("name"), folder.name);
        obj.insert(QStringLiteral("pages"), pagesToJson(folder.pages));
        foldersArray.append(obj);
    }
    group.writeEntry(QStringLiteral("folders"), QJsonDocument(foldersArray).toJson(QJsonDocument::Compact));
    cfg->sync();
}

void ItemArrangementProxyModel::syncWithApps()
{
    const auto &apps = AppsModel::instance();
    const auto &entries = apps.entries();

    // An empty application list usually means the app index has not finished
    // loading (or failed to load). Never wipe the saved arrangement in that case.
    if (entries.isEmpty())
        return;

    QSet<QString> known;
    known.reserve(entries.size());
    for (const auto &entry : entries)
        known.insert(entry.desktopId);

    // Remove uninstalled apps from folder pages and drop folders left empty.
    // Iterate backwards by index: removing elements while iterating a stale copy
    // (or holding iterators across mutations) corrupts indices and reads out of bounds.
    for (int fi = m_folders.size() - 1; fi >= 0; --fi) {
        auto &folderPages = m_folders[fi].pages;
        for (auto &fp : folderPages) {
            for (int j = fp.size() - 1; j >= 0; --j) {
                if (!known.contains(fp.at(j)))
                    fp.removeAt(j);
            }
        }
        normalizePages(folderPages);
        bool hasItems = false;
        for (const auto &p : std::as_const(folderPages)) {
            if (!p.isEmpty()) {
                hasItems = true;
                break;
            }
        }
        if (!hasItems)
            m_folders.removeAt(fi);
    }

    // Remove uninstalled apps and references to deleted folders from top pages.
    for (auto &page : m_topPages) {
        for (int j = page.size() - 1; j >= 0; --j) {
            const QString &id = page.at(j);
            const bool keep = id.startsWith(kInternalFolderPrefix)
                ? folderIndex(folderKey(id).toInt()) >= 0
                : known.contains(id);
            if (!keep)
                page.removeAt(j);
        }
    }

    // Collect every already-placed id (top pages and folders) to find new apps.
    QSet<QString> placed;
    for (const auto &page : std::as_const(m_topPages)) {
        for (const auto &id : page)
            placed.insert(id);
    }
    for (const auto &folder : std::as_const(m_folders)) {
        for (const auto &page : folder.pages) {
            for (const auto &id : page)
                placed.insert(id);
        }
    }

    QStringList missing;
    for (const auto &entry : entries) {
        if (!placed.contains(entry.desktopId))
            missing << entry.desktopId;
    }
    if (m_topPages.isEmpty())
        m_topPages.append(QStringList());
    for (const auto &id : missing) {
        if (m_topPages.last().size() >= kMaxItemsPerPage)
            m_topPages.append(QStringList());
        m_topPages.last().append(id);
    }

    normalizePages(m_topPages);
    save();
    refreshArrangement();
}

int ItemArrangementProxyModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid())
        return 0;
    int count = 0;
    for (const auto &page : m_topPages)
        count += page.size();
    return count;
}

QString ItemArrangementProxyModel::appDisplayName(const QString &desktopId) const
{
    const int row = AppsModel::instance().indexFromDesktopId(desktopId);
    if (row < 0)
        return desktopId;
    return AppsModel::instance().data(AppsModel::instance().index(row), Qt::DisplayRole).toString();
}

QStringList ItemArrangementProxyModel::appIconNames(const QString &desktopId) const
{
    const int row = AppsModel::instance().indexFromDesktopId(desktopId);
    if (row < 0)
        return QStringList();
    return QStringList{AppsModel::instance().data(AppsModel::instance().index(row), AppsModel::IconNameRole).toString()};
}

QString ItemArrangementProxyModel::displayNameOf(const QString &itemId) const
{
    const QString folderStr = folderKey(itemId);
    if (!folderStr.isEmpty()) {
        const int idx = folderIndex(folderStr.toInt());
        if (idx >= 0)
            return m_folders.at(idx).name;
        return QStringLiteral("Folder");
    }
    return appDisplayName(itemId);
}

QVariant ItemArrangementProxyModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= rowCount())
        return {};

    int remaining = index.row();
    int page = 0;
    int posInPage = 0;
    QString itemId;
    for (; page < m_topPages.size(); ++page) {
        const auto &p = m_topPages.at(page);
        if (remaining < p.size()) {
            posInPage = remaining;
            itemId = p.at(remaining);
            break;
        }
        remaining -= p.size();
    }
    if (itemId.isEmpty())
        return {};

    const QString folderStr = folderKey(itemId);
    const bool isFolder = !folderStr.isEmpty();
    int folderIdNumber = isFolder ? folderStr.toInt() : 0;
    int appRow = isFolder ? -1 : AppsModel::instance().indexFromDesktopId(itemId);

    switch (role) {
    case Qt::DisplayRole:
        return displayNameOf(itemId);
    case AppsModel::DesktopIdRole:
        return itemId;
    case AppsModel::IconNameRole:
    case Qt::DecorationRole:
        return isFolder ? QString() : (appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::IconNameRole) : QStringLiteral("application-x-desktop"));
    case AppsModel::NameRole:
        return displayNameOf(itemId);
    case AppsModel::GenericNameRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::GenericNameRole) : QString();
    case AppsModel::DescriptionRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::DescriptionRole) : QString();
    case AppsModel::DDECategoryRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::DDECategoryRole) : 10;
    case AppsModel::CategoriesRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::CategoriesRole) : QStringList();
    case AppsModel::IsAutoStartRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::IsAutoStartRole) : false;
    case AppsModel::LastLaunchedTimeRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::LastLaunchedTimeRole) : 0;
    case AppsModel::LaunchedTimesRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::LaunchedTimesRole) : 0;
    case AppsModel::InstalledTimeRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::InstalledTimeRole) : 0;
    case AppsModel::RecentInstallationRole:
        return appRow >= 0 ? AppsModel::instance().data(AppsModel::instance().index(appRow), AppsModel::RecentInstallationRole) : false;
    case PageRole:
        return page;
    case IndexInPageRole:
        return posInPage;
    case FolderIdNumberRole:
        return folderIdNumber;
    case IconsNameRole:
    case FolderIconsNameRole: {
        if (!isFolder)
            return QStringList();
        const int fi = folderIndex(folderIdNumber);
        if (fi < 0)
            return QStringList();
        QStringList icons;
        for (const auto &fp : m_folders.at(fi).pages) {
            for (const auto &child : fp)
                icons << appIconNames(child);
            if (icons.size() >= 4)
                break;
        }
        return icons.mid(0, 4);
    }
    case ItemTypeRole:
        return isFolder ? FolderItemType : AppItemType;
    default:
        return {};
    }
}

QHash<int, QByteArray> ItemArrangementProxyModel::roleNames() const
{
    auto roles = AppsModel::instance().roleNames();
    roles.insert(PageRole, QByteArrayLiteral("page"));
    roles.insert(IndexInPageRole, QByteArrayLiteral("indexInPage"));
    roles.insert(FolderIdNumberRole, QByteArrayLiteral("folderIdNumber"));
    roles.insert(IconsNameRole, QByteArrayLiteral("icons"));
    roles.insert(FolderIconsNameRole, QByteArrayLiteral("folderIcons"));
    roles.insert(ItemTypeRole, QByteArrayLiteral("itemType"));
    return roles;
}

int ItemArrangementProxyModel::pageCount(int folderId) const
{
    return pagesForFolder(folderId).size();
}

void ItemArrangementProxyModel::updateFolderName(int folderId, const QString &name)
{
    const int idx = folderIndex(folderId);
    if (idx < 0 || m_folders.at(idx).name == name)
        return;
    m_folders[idx].name = name;
    save();
    refreshArrangement();
}

int ItemArrangementProxyModel::creatEmptyPage(int folderId)
{
    auto &pages = pagesForFolder(folderId);
    pages.append(QStringList());
    save();
    if (folderId == 0)
        Q_EMIT topLevelPageCountChanged();
    else
        Q_EMIT folderPageCountChanged(folderId);
    refreshArrangement();
    return pages.size() - 1;
}

void ItemArrangementProxyModel::removeEmptyPage()
{
    if (m_topPages.size() <= 1)
        return;
    for (int i = m_topPages.size() - 1; i >= 0; --i) {
        if (m_topPages.at(i).isEmpty()) {
            m_topPages.removeAt(i);
            save();
            Q_EMIT topLevelPageCountChanged();
            refreshArrangement();
            return;
        }
    }
}

void ItemArrangementProxyModel::setFolderModel(QAbstractItemModel *model)
{
    if (m_folderModel == model)
        return;
    m_folderModel = model;
    refreshArrangement();
}

void ItemArrangementProxyModel::refreshArrangement()
{
    normalizePages(m_topPages);
    beginResetModel();
    endResetModel();
    Q_EMIT topLevelPageCountChanged();
}

int ItemArrangementProxyModel::findItemPage(const QString &itemId, const QList<QStringList> &pages, int *indexInPage) const
{
    for (int p = 0; p < pages.size(); ++p) {
        const int idx = pages.at(p).indexOf(itemId);
        if (idx >= 0) {
            if (indexInPage)
                *indexInPage = idx;
            return p;
        }
    }
    return -1;
}

void ItemArrangementProxyModel::removeItem(const QString &itemId)
{
    for (auto &page : m_topPages)
        page.removeAll(itemId);
    for (auto &folder : m_folders) {
        for (auto &page : folder.pages)
            page.removeAll(itemId);
    }
}

void ItemArrangementProxyModel::insertItem(const QString &itemId, int folderId, int page, int index)
{
    auto &pages = pagesForFolder(folderId);
    while (pages.size() <= page)
        pages.append(QStringList());
    auto &target = pages[page];
    target.insert(qBound(0, index, target.size()), itemId);
    normalizePages(pages);
}

void ItemArrangementProxyModel::bringToFront(const QString &id)
{
    const int page = findItemPage(id, m_topPages);
    if (page < 0)
        return;
    beginResetModel();
    removeItem(id);
    if (m_topPages.first().size() >= kMaxItemsPerPage) {
        m_topPages.prepend(QStringList());
        normalizePages(m_topPages);
    }
    m_topPages.first().prepend(id);
    endResetModel();
    save();
    Q_EMIT itemBroughtToFront();
}

void ItemArrangementProxyModel::commitDndOperation(const QString &dragId, const QString &dropId, DndOperation op, int pageHint)
{
    if (dragId.isEmpty() || dragId == dropId)
        return;

    beginResetModel();
    const QString dragFolderKey = folderKey(dragId);
    const QString dropFolderKey = folderKey(dropId);
    const int dropFolderId = dropFolderKey.isEmpty() ? 0 : dropFolderKey.toInt();

    // Dragging onto "internal/folders/0" with a page hint means dropping onto a page.
    if (dropId == kInternalFolderPrefix + QLatin1Char('0') && pageHint >= 0) {
        removeItem(dragId);
        insertItem(dragId, 0, pageHint, pagesForFolder(0).at(qMin(pageHint, pagesForFolder(0).size() - 1)).size());
    } else if (op == DndJoin && !dropFolderKey.isEmpty()) {
        // Join an existing folder.
        removeItem(dragId);
        const int idx = folderIndex(dropFolderId);
        if (idx >= 0) {
            auto &pages = m_folders[idx].pages;
            if (pages.last().size() >= kMaxItemsPerPage)
                pages.append(QStringList());
            pages.last().append(dragId);
        }
    } else if (op == DndJoin && !dragFolderKey.isEmpty() && dropFolderKey.isEmpty()) {
        // Drag a folder onto an app: unwrap its items next to the target app.
        const int srcIdx = folderIndex(dragFolderKey.toInt());
        if (srcIdx >= 0) {
            QStringList children;
            for (const auto &p : m_folders.at(srcIdx).pages)
                children << p;
            removeItem(dragId);
            m_folders.removeAt(srcIdx);
            int pos = 0;
            const int dp = findItemPage(dropId, m_topPages, &pos);
            for (const auto &child : children) {
                removeItem(child);
                insertItem(child, 0, qMax(0, dp), pos++);
            }
        }
    } else if (!dragFolderKey.isEmpty() && !dropFolderKey.isEmpty() && op == DndJoin) {
        // Merge two folders.
        const int srcIdx = folderIndex(dragFolderKey.toInt());
        const int dstIdx = folderIndex(dropFolderId);
        if (srcIdx >= 0 && dstIdx >= 0 && srcIdx != dstIdx) {
            for (const auto &p : m_folders.at(srcIdx).pages) {
                for (const auto &child : p)
                    m_folders[dstIdx].pages.last().append(child);
            }
            normalizePages(m_folders[dstIdx].pages);
            removeItem(dragId);
            m_folders.removeAt(srcIdx);
        }
    } else {
        // Reorder / prepend / append, or create a folder on DndJoin over an app.
        if (op == DndJoin && dropFolderKey.isEmpty() && dragFolderKey.isEmpty()) {
            Folder folder;
            folder.id = m_nextFolderId++;
            folder.name = QStringLiteral("Folder %1").arg(folder.id);
            folder.pages.append({dragId, dropId});
            m_folders.append(folder);
            removeItem(dragId);
            removeItem(dropId);
            int pos = 0;
            const int dp = findItemPage(dropId, m_topPages, &pos);
            if (dp < 0)
                pos = 0;
            insertItem(kInternalFolderPrefix + QString::number(folder.id), 0, qMax(0, dp), pos);
            Q_EMIT folderPageCountChanged(folder.id);
        } else {
            removeItem(dragId);
            int dropPage = findItemPage(dropId, m_topPages);
            if (dropPage < 0)
                dropPage = 0;
            const int dropPos = m_topPages.value(dropPage).indexOf(dropId);
            const int insertPos = op == DndPrepend ? dropPos : (op == DndAppend ? dropPos + 1 : dropPos);
            insertItem(dragId, 0, dropPage, insertPos);
        }
    }
    endResetModel();
    save();
    Q_EMIT topLevelPageCountChanged();
}

void ItemArrangementProxyModel::resetArrangement()
{
    beginResetModel();
    m_topPages = {QStringList()};
    m_folders.clear();
    m_nextFolderId = 1;
    endResetModel();
    syncWithApps();
}
