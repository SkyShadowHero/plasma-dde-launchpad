// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>
#include <QHash>
#include <QObject>
#include <QStringList>
#include <QVariantMap>
#include <QtQml/qqml.h>

class QFileSystemWatcher;
class QTimer;

// KDE-native replacement for the DDE `dde-apps` application model adapter.
// Reads XDG desktop entries through KApplicationTrader and keeps the exact
// role set expected by the ported launchpad QML.
class AppsModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged FINAL)
    Q_PROPERTY(QVariantMap ddeCategories READ ddeCategories NOTIFY ddeCategoriesChanged FINAL)
    Q_PROPERTY(QVariantList categoryList READ categoryList NOTIFY categoryListChanged FINAL)
    QML_NAMED_ELEMENT(AppsModel)
    QML_SINGLETON

public:
    enum Roles {
        DesktopIdRole = Qt::UserRole,
        CategoriesRole,
        DDECategoryRole,
        IconNameRole,
        NameRole,
        InstalledTimeRole,
        LastLaunchedTimeRole,
        LaunchedTimesRole,
        IsAutoStartRole,
        VendorRole,
        GenericNameRole,
        DescriptionRole,
        RecentInstallationRole,
        TransliteratedRole = 0x1000,
        AllTransliteratedRole,
        ProxyModelExtendedRole = 0x10000
    };
    Q_ENUM(Roles)

    static AppsModel &instance();
    static AppsModel *create(QQmlEngine *, QJSEngine *)
    {
        auto *self = &instance();
        QQmlEngine::setObjectOwnership(self, QQmlEngine::CppOwnership);
        return self;
    }

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    bool ready() const;
    QVariantMap ddeCategories() const;
    QVariantList categoryList() const;
    Q_INVOKABLE QString categoryName(int index) const;
    Q_INVOKABLE QString categoryIcon(int index) const;
    Q_INVOKABLE QVariantList categoriesWithApps() const;
    Q_INVOKABLE int categoryCount() const;
    Q_INVOKABLE int indexFromDesktopId(const QString &desktopId) const;
    Q_INVOKABLE QString normalizedDesktopId(const QString &sourceId) const;
    Q_INVOKABLE static bool isRecentInstallation(qint64 installedTime);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void recordLaunch(const QString &desktopId);
    Q_INVOKABLE void setExcludedAppIdList(const QStringList &ids);
    Q_INVOKABLE void setAutoStartState(const QString &desktopId, bool on);

    struct AppEntry {
        QString desktopId;
        QString name;
        QString genericName;
        QString description;
        QString iconName;
        QStringList categories;
        // Every Plasma system-menu category this app belongs to. Kickoff shows
        // an app in each matching category, so keep the full list instead of
        // collapsing it to a single guessed group.
        QList<int> plasmaCategories;
        int ddeCategory = -1;
        QString vendor;
        QString transliterated;
        QString allTransliterated;
        qint64 installedTime = 0;
        qint64 lastLaunchedTime = 0;
        int launchedTimes = 0;
        bool autoStart = false;
        bool recentInstallation = false;
    };

    const QList<AppEntry> &entries() const { return m_entries; }

public Q_SLOTS:
    void setReady(bool ready);
    void setDdeCategories(const QVariantMap &categories);

Q_SIGNALS:
    void readyChanged(bool ready);
    void ddeCategoriesChanged();
    void categoryListChanged();

private:
    explicit AppsModel(QObject *parent = nullptr);
    void loadApplications();
    void loadUsage();
    void saveUsage();
    void updateAutoStartFlags();

    QList<AppEntry> m_entries;
    struct PlasmaCategory {
        QString name;
        QString icon;
    };
    QList<PlasmaCategory> m_plasmaCategories;
    QList<int> m_categoryCounts;
    QStringList m_excludedAppIdList;
    QVariantMap m_ddeCategories;
    QHash<QString, qint64> m_installTimes;
    QHash<QString, qint64> m_lastLaunchedTimes;
    QHash<QString, int> m_launchedTimes;
    QFileSystemWatcher *m_watcher = nullptr;
    QTimer *m_refreshTimer = nullptr;
    bool m_ready = false;
};
