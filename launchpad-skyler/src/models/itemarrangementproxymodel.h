// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QVariantMap>
#include <QQmlEngine>
#include <QtQml/qqml.h>

#include "appsmodel.h"

class QAbstractItemModel;

// Self-contained implementation of the arrangement layer that DDE delegates
// to the `org.deepin.ds.dde-apps` applet. Persists folders, pages and custom
// ordering in KConfig so fullscreen drag-and-drop behaves like upstream.
class ItemArrangementProxyModel : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ItemArrangementProxyModel)
    QML_SINGLETON

public:
    enum ItemType {
        AppItemType = 0,
        FolderItemType = 1
    };
    Q_ENUM(ItemType)

    enum Roles {
        PageRole = AppsModel::ProxyModelExtendedRole,
        IndexInPageRole,
        FolderIdNumberRole,
        IconsNameRole,
        ItemTypeRole,
        FolderIconsNameRole
    };
    Q_ENUM(Roles)

    enum DndOperation {
        DndPrepend = -1,
        DndJoin = 0,
        DndAppend = 1
    };
    Q_ENUM(DndOperation)

    static constexpr int kMaxItemsPerPage = 8 * 4;

    static ItemArrangementProxyModel &instance();
    static ItemArrangementProxyModel *create(QQmlEngine *, QJSEngine *)
    {
        auto *model = &instance();
        QQmlEngine::setObjectOwnership(model, QQmlEngine::CppOwnership);
        return model;
    }

    Q_INVOKABLE int pageCount(int folderId = 0) const;
    Q_INVOKABLE void updateFolderName(int folderId, const QString &name);
    Q_INVOKABLE void bringToFront(const QString &id);
    Q_INVOKABLE void commitDndOperation(const QString &dragId, const QString &dropId, DndOperation op, int pageHint = -1);
    Q_INVOKABLE int creatEmptyPage(int folderId = 0);
    Q_INVOKABLE void removeEmptyPage();
    Q_INVOKABLE void resetArrangement();

    void setFolderModel(QAbstractItemModel *model);
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

public Q_SLOTS:
    void refreshArrangement();

Q_SIGNALS:
    void topLevelPageCountChanged();
    void folderPageCountChanged(int folderId);
    void itemBroughtToFront();

private:
    explicit ItemArrangementProxyModel(QObject *parent = nullptr);

    struct Folder {
        int id = 0;
        QString name;
        QList<QStringList> pages;
    };

    void load();
    void save();
    void syncWithApps();
    QList<QStringList> &pagesForFolder(int folderId);
    const QList<QStringList> &pagesForFolder(int folderId) const;
    int folderIndex(int folderId) const;
    int findItemPage(const QString &itemId, const QList<QStringList> &pages, int *indexInPage = nullptr) const;
    void removeItem(const QString &itemId);
    void insertItem(const QString &itemId, int folderId, int page, int index);
    void normalizePages(QList<QStringList> &pages);
    QString folderKey(const QString &itemId) const;
    QString appDisplayName(const QString &desktopId) const;
    QStringList appIconNames(const QString &desktopId) const;
    QString displayNameOf(const QString &itemId) const;

    QPointer<QAbstractItemModel> m_folderModel;
    QList<QStringList> m_topPages;
    QList<Folder> m_folders;
    int m_nextFolderId = 1;
    bool m_loading = false;
};
