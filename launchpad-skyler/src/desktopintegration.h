// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QRect>
#include <QString>
#include <QtQml/qqml.h>

// KDE/Plasma integration facade replacing DDE-specific D-Bus and DTK calls.
class DesktopIntegration : public QObject
{
    Q_OBJECT
    Q_PROPERTY(Qt::ArrowType dockPosition READ dockPosition WRITE setDockPosition NOTIFY dockPositionChanged)
    Q_PROPERTY(QRect dockGeometry READ dockGeometry WRITE setDockGeometry NOTIFY dockGeometryChanged)
    Q_PROPERTY(uint dockSpacing READ dockSpacing NOTIFY dockSpacingChanged)
    Q_PROPERTY(QString backgroundUrl READ backgroundUrl NOTIFY backgroundUrlChanged)
    Q_PROPERTY(qreal opacity READ opacity NOTIFY opacityChanged FINAL)
    Q_PROPERTY(double scaleFactor READ scaleFactor NOTIFY scaleFactorChanged FINAL)
    Q_PROPERTY(qreal iconScaleFactor READ iconScaleFactor WRITE setIconScaleFactor NOTIFY iconScaleFactorChanged FINAL)
    Q_PROPERTY(uint dummyPackagesRevision READ dummyPackagesRevision NOTIFY dummyPackagesChanged FINAL)
    QML_NAMED_ELEMENT(DesktopIntegration)
    QML_SINGLETON

public:
    static DesktopIntegration &instance();
    static DesktopIntegration *create(QQmlEngine *qmlEngine, QJSEngine *jsEngine);

    Q_INVOKABLE static QString currentDE();
    Q_INVOKABLE static bool isTreeLand();
    Q_INVOKABLE static void openSystemSettings();
    Q_INVOKABLE static void launchByDesktopId(const QString &desktopId);
    Q_INVOKABLE static void editDesktopFile(const QString &desktopId);
    Q_INVOKABLE static QString environmentVariable(const QString &env);
    Q_INVOKABLE static double disableScale(const QString &desktopId);
    Q_INVOKABLE static void setDisableScale(const QString &desktopId, double disableScale);
    Q_INVOKABLE static void showFolder(int location);
    Q_INVOKABLE static void showUrl(const QString &url);
    Q_INVOKABLE bool appIsCompulsoryForDesktop(const QString &desktopId);
    Q_INVOKABLE bool appIsDummyPackage(const QString &desktopId);

    Qt::ArrowType dockPosition() const;
    void setDockPosition(Qt::ArrowType position);
    QRect dockGeometry() const;
    Q_INVOKABLE void setDockGeometry(const QRect &geometry);
    uint dockSpacing() const;
    QString backgroundUrl() const;
    Q_INVOKABLE void refreshBackground();

    Q_INVOKABLE bool isDockedApp(const QString &desktopId) const;
    Q_INVOKABLE void sendToDock(const QString &desktopId);
    Q_INVOKABLE void removeFromDock(const QString &desktopId);
    Q_INVOKABLE bool isOnDesktop(const QString &desktopId) const;
    Q_INVOKABLE void sendToDesktop(const QString &desktopId);
    Q_INVOKABLE void removeFromDesktop(const QString &desktopId);
    Q_INVOKABLE bool isAutoStart(const QString &desktopId) const;
    Q_INVOKABLE void setAutoStart(const QString &desktopId, bool on = true);
    Q_INVOKABLE bool shouldSkipConfirmUninstallDialog(const QString &desktopId) const;
    Q_INVOKABLE void uninstallApp(const QString &desktopId);
    Q_INVOKABLE double scaleFactor() const;
    qreal opacity() const;
    qreal iconScaleFactor() const;
    void setIconScaleFactor(qreal factor);
    uint dummyPackagesRevision() const { return m_dummyPackagesRevision; }

Q_SIGNALS:
    void dockPositionChanged();
    void dockGeometryChanged();
    void dockSpacingChanged();
    void backgroundUrlChanged();
    void opacityChanged();
    void scaleFactorChanged();
    void iconScaleFactorChanged();
    void dummyPackagesChanged();

private:
    explicit DesktopIntegration(QObject *parent = nullptr);
    QString wallpaperPath() const;
    void updateBlurhash();

    Qt::ArrowType m_dockPosition = Qt::DownArrow;
    QRect m_dockGeometry;
    QString m_backgroundUrl;
    qreal m_iconScaleFactor = 1.0;
    uint m_dummyPackagesRevision = 0;
};
