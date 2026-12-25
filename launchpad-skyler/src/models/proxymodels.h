// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QPointer>
#include <QRegularExpression>
#include <QSortFilterProxyModel>
#include <QStringList>
#include <QVariantMap>
#include <QQmlEngine>
#include <QtQml/qqml.h>

#include "appsmodel.h"
#include "itemarrangementproxymodel.h"

// Persistent user preferences (pinned / recommendations / removed recent).
class UsagePreferences : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(UsagePreferences)
    QML_SINGLETON
    Q_PROPERTY(QStringList pinned READ pinned NOTIFY changed FINAL)
    Q_PROPERTY(bool autoRecommend READ autoRecommend WRITE setAutoRecommend NOTIFY changed FINAL)

public:
    static UsagePreferences &instance();
    static UsagePreferences *create(QQmlEngine *, QJSEngine *)
    {
        auto *p = &instance();
        QQmlEngine::setObjectOwnership(p, QQmlEngine::CppOwnership);
        return p;
    }

    const QStringList &pinned() const { return m_pinned; }
    bool autoRecommend() const { return m_autoRecommend; }
    void setAutoRecommend(bool enabled);
    Q_INVOKABLE void setPinned(const QString &id, bool pinned);
    Q_INVOKABLE void movePin(const QString &id, const QString &target, bool before = false);
    Q_INVOKABLE void dontRecommend(const QString &id);
    Q_INVOKABLE void removeRecent(const QString &id);
    Q_INVOKABLE bool canRecommend(const QString &id) const;
    Q_INVOKABLE bool showInRecent(const QString &id) const;

Q_SIGNALS:
    void changed();

private:
    UsagePreferences();
    void save();

    QStringList m_pinned;
    QStringList m_dontRecommend;
    QStringList m_removedRecent;
    bool m_autoRecommend = true;
};

// Sorting mode for the left application list in WindowedFrame.
class CategorizedSortProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(CategoryType categoryType READ categoryType WRITE setCategoryType NOTIFY categoryTypeChanged)
    Q_PROPERTY(QString sortRoleName READ sortRoleName NOTIFY categoryTypeChanged)
    Q_PROPERTY(QString sectionRoleName READ sectionRoleName NOTIFY sectionRoleNameChanged)
    QML_NAMED_ELEMENT(CategorizedSortProxyModel)
    QML_SINGLETON

public:
    enum CategoryType {
        Alphabetary,
        DDECategory,
        FreeCategory,
    };
    Q_ENUM(CategoryType)

    static CategorizedSortProxyModel &instance();
    static CategorizedSortProxyModel *create(QQmlEngine *, QJSEngine *)
    {
        auto *m = &instance();
        QQmlEngine::setObjectOwnership(m, QQmlEngine::CppOwnership);
        return m;
    }

    void setCategoryType(CategoryType categoryType);
    CategoryType categoryType() const;
    QString sortRoleName() const;
    QString sectionRoleName() const { return m_sectionRoleName; }
    Q_INVOKABLE QList<QString> alphabetarySections() const;
    Q_INVOKABLE QList<int> DDECategorySections() const;
    Q_INVOKABLE QString sectionLetterForRow(int row) const;
    Q_INVOKABLE int categoryForRow(int row) const;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

Q_SIGNALS:
    void categoryTypeChanged();
    void sectionRoleNameChanged();

protected:
    bool lessThan(const QModelIndex &source_left, const QModelIndex &source_right) const override;

private:
    static constexpr int SectionLetterRole = Qt::UserRole + 500;
    explicit CategorizedSortProxyModel(QObject *parent = nullptr);
    CategoryType m_categoryType = Alphabetary;
    QString m_sectionRoleName;
};

// Category-only view. Plasma's Kicker shows an application once in every
// system-menu category it belongs to; a single sorted source list cannot do
// that, so this model flattens the membership lists into (app, category)
// rows. Only used while the All Apps list is in category mode.
class CategoryAppsProxyModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    QML_NAMED_ELEMENT(CategoryAppsProxyModel)
    QML_SINGLETON

public:
    static CategoryAppsProxyModel &instance();
    static CategoryAppsProxyModel *create(QQmlEngine *, QJSEngine *)
    {
        auto *m = &instance();
        QQmlEngine::setObjectOwnership(m, QQmlEngine::CppOwnership);
        return m;
    }

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;
    Q_INVOKABLE int categoryForRow(int row) const;
    Q_INVOKABLE int categoryAppCount(int category) const;
    Q_INVOKABLE QList<int> DDECategorySections() const;

Q_SIGNALS:
    void countChanged();

private:
    explicit CategoryAppsProxyModel(QObject *parent = nullptr);
    void rebuild();

    struct Row {
        int sourceRow = -1;
        int category = -1;
    };
    QVector<Row> m_rows;
};

// Generic role-based sort proxy (mirrors KDAB KDToolBox SortFilterProxyModel).
class SortProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(int sortRole READ sortRole WRITE setSortRole NOTIFY sortRoleChanged)
    Q_PROPERTY(int sortColumn READ sortColumn WRITE setSortColumn NOTIFY sortColumnChanged)
    QML_NAMED_ELEMENT(SortProxyModel)

public:
    explicit SortProxyModel(QObject *parent = nullptr);
    int sortRole() const { return m_sortRole; }
    void setSortRole(int role);
    int sortColumn() const { return m_sortColumn; }
    void setSortColumn(int column);

Q_SIGNALS:
    void sortRoleChanged();
    void sortColumnChanged();

protected:
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

private:
    int m_sortRole = Qt::DisplayRole;
    int m_sortColumn = 0;
};

class FreeSortProxyModel : public SortProxyModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(FreeSortProxyModel)

public:
    explicit FreeSortProxyModel(QObject *parent = nullptr);

protected:
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;
};

// Weighted application search with launch-count tie-breaking.
class SearchFilterProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    QML_NAMED_ELEMENT(SearchFilterProxyModel)
    QML_SINGLETON

public:
    static SearchFilterProxyModel &instance();
    static SearchFilterProxyModel *create(QQmlEngine *, QJSEngine *)
    {
        auto *m = &instance();
        QQmlEngine::setObjectOwnership(m, QQmlEngine::CppOwnership);
        return m;
    }

    Q_INVOKABLE void setFilterRegularExpression(const QString &pattern);
    Q_INVOKABLE void invalidate();

Q_SIGNALS:
    void countChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

private:
    explicit SearchFilterProxyModel(QObject *parent = nullptr);
    int matchRank(const QModelIndex &index) const;
    QString m_query;
};

// Pinned-first, usage-weighted recommendation list for WindowedFrame.
class FrequentlyUsedProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(QAbstractItemModel *recentlyOpenedModel READ recentlyOpenedModel WRITE setRecentlyOpenedModel NOTIFY recentlyOpenedModelChanged)
    Q_PROPERTY(QByteArray desktopIdRole READ desktopIdRole WRITE setDesktopIdRole)
    Q_PROPERTY(QByteArray launchedTimesRole READ launchedTimesRole WRITE setLaunchedTimesRole)
    Q_PROPERTY(QByteArray lastLaunchedTimeRole READ lastLaunchedTimeRole WRITE setLastLaunchedTimeRole)
    QML_NAMED_ELEMENT(FrequentlyUsedProxyModel)

public:
    explicit FrequentlyUsedProxyModel(QObject *parent = nullptr);
    QAbstractItemModel *recentlyOpenedModel() const { return m_recentlyOpenedModel; }
    void setRecentlyOpenedModel(QAbstractItemModel *model);
    QByteArray desktopIdRole() const { return m_desktopIdRole; }
    void setDesktopIdRole(const QByteArray &role) { m_desktopIdRole = role; }
    QByteArray launchedTimesRole() const { return m_launchedTimesRole; }
    void setLaunchedTimesRole(const QByteArray &role) { m_launchedTimesRole = role; }
    QByteArray lastLaunchedTimeRole() const { return m_lastLaunchedTimeRole; }
    void setLastLaunchedTimeRole(const QByteArray &role) { m_lastLaunchedTimeRole = role; }

Q_SIGNALS:
    void recentlyOpenedModelChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

private:
    QPointer<QAbstractItemModel> m_recentlyOpenedModel;
    QByteArray m_desktopIdRole = "desktopId";
    QByteArray m_launchedTimesRole = "launchedTimes";
    QByteArray m_lastLaunchedTimeRole = "lastLaunchedTime";
};

// Applications ordered by their last launch time, newest first.
class RecentlyOpenedProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(int lastLaunchedTimeRole READ lastLaunchedTimeRole WRITE setLastLaunchedTimeRole)
    Q_PROPERTY(int launchedTimesRole READ launchedTimesRole WRITE setLaunchedTimesRole)
    QML_NAMED_ELEMENT(RecentlyOpenedProxyModel)

public:
    explicit RecentlyOpenedProxyModel(QObject *parent = nullptr);
    int lastLaunchedTimeRole() const { return m_lastLaunchedTimeRole; }
    void setLastLaunchedTimeRole(int role) { m_lastLaunchedTimeRole = role; }
    int launchedTimesRole() const { return m_launchedTimesRole; }
    void setLaunchedTimesRole(int role) { m_launchedTimesRole = role; }

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

private:
    int m_lastLaunchedTimeRole = AppsModel::LastLaunchedTimeRole;
    int m_launchedTimesRole = AppsModel::LaunchedTimesRole;
};

class CountLimitProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(int maxRowCount READ maxRowCount WRITE setMaxRowCount NOTIFY maxRowCountChanged)
    Q_PROPERTY(int rowOffset READ rowOffset WRITE setRowOffset NOTIFY rowOffsetChanged)
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    QML_NAMED_ELEMENT(CountLimitProxyModel)

public:
    explicit CountLimitProxyModel(QObject *parent = nullptr);
    int maxRowCount() const { return m_maxRowCount; }
    void setMaxRowCount(int count);
    int rowOffset() const { return m_rowOffset; }
    void setRowOffset(int offset);
    Q_INVOKABLE QString desktopIdAt(int row) const;

Q_SIGNALS:
    void maxRowCountChanged();
    void rowOffsetChanged();
    void countChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;

private:
    int m_maxRowCount = INT_MAX;
    int m_rowOffset = 0;
};

class MultipageSortFilterProxyModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(int folderId READ folderId WRITE setFolderId NOTIFY filterChanged)
    Q_PROPERTY(int pageId READ pageId WRITE setPageId NOTIFY filterChanged)
    Q_PROPERTY(bool filterOnlyMode READ filterOnlyMode WRITE setFilterOnlyMode NOTIFY filterChanged)
    QML_NAMED_ELEMENT(MultipageSortFilterProxyModel)

public:
    explicit MultipageSortFilterProxyModel(QObject *parent = nullptr);
    int folderId() const { return m_folderId; }
    void setFolderId(int id);
    int pageId() const { return m_pageId; }
    void setPageId(int id);
    bool filterOnlyMode() const { return m_filterOnlyMode; }
    void setFilterOnlyMode(bool on);

Q_SIGNALS:
    void filterChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;

private:
    int m_folderId = 0;
    int m_pageId = 0;
    bool m_filterOnlyMode = false;
};

// Exposes the top-level page count as a list model for the horizontal ListView.
class ItemsPageModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(QAbstractItemModel *sourceModel READ sourceModel WRITE setSourceModel NOTIFY sourceModelChanged)
    QML_NAMED_ELEMENT(ItemsPageModel)

public:
    explicit ItemsPageModel(QObject *parent = nullptr);
    QAbstractItemModel *sourceModel() const { return m_sourceModel; }
    void setSourceModel(QAbstractItemModel *model);
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    Q_INVOKABLE int pageCount() const { return rowCount(); }

Q_SIGNALS:
    void sourceModelChanged();

private:
    QPointer<QAbstractItemModel> m_sourceModel;
};
