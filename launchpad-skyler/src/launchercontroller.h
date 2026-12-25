// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QFont>
#include <QObject>
#include <QQuickItem>
#include <QQmlEngine>
#include <QtQml/qqml.h>

class QTimer;
class LauncherControllerAdaptor;

// QML singleton controlling visibility, frame switching and the DDE-compatible
// org.deepin.dde.Launcher1 D-Bus interface.
class LauncherController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool visible READ visible WRITE setVisible NOTIFY visibleChanged)
    Q_PROPERTY(QString currentFrame READ currentFrame WRITE setCurrentFrame NOTIFY currentFrameChanged)
    Q_PROPERTY(QString currentScreen READ currentScreen WRITE setCurrentScreen NOTIFY currentScreenChanged)
    Q_PROPERTY(bool isFullScreenFrame READ isFullScreenFrame NOTIFY currentFrameChanged)
    QML_NAMED_ELEMENT(LauncherController)
    QML_SINGLETON
    friend class LauncherControllerAdaptor;

public:
    static LauncherController &instance();
    static LauncherController *create(QQmlEngine *, QJSEngine *)
    {
        auto *c = &instance();
        QQmlEngine::setObjectOwnership(c, QQmlEngine::CppOwnership);
        return c;
    }
    ~LauncherController() override;

    bool visible() const;
    void setVisible(bool visible);
    bool isFullScreenFrame() const;
    QString currentFrame() const;
    void setCurrentFrame(const QString &frame);
    QString currentScreen() const;
    void setCurrentScreen(const QString &screen);

    Q_INVOKABLE void hideWithTimer();
    Q_INVOKABLE void setAvoidHide(bool avoidHide);
    Q_INVOKABLE void cancelHide();
    Q_INVOKABLE QFont adjustFontWeight(const QFont &f, QFont::Weight weight);
    Q_INVOKABLE void closeAllPopups();
    Q_INVOKABLE void showHelp();
    Q_INVOKABLE void setCurrentFrameToWindowedFrame();
    Q_INVOKABLE void toggle();
    Q_INVOKABLE QQuickItem *windowBackgroundItem(QObject *window) const;

Q_SIGNALS:
    void currentFrameChanged();
    void currentScreenChanged();
    void visibleChanged(bool visible);

private:
    explicit LauncherController(QObject *parent = nullptr);
    void registerDBus();

    QTimer *m_timer = nullptr;
    LauncherControllerAdaptor *m_adaptor = nullptr;
    bool m_visible = false;
    QString m_currentFrame;
    QString m_currentScreen;
    bool m_pendingHide = false;
    bool m_avoidHide = true;
};

// DDE compatibility D-Bus adaptor: keeps scripts that call
// `qdbus org.deepin.dde.Launcher1 /org/deepin/dde/Launcher1 Toggle` working.
class LauncherControllerAdaptor : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.deepin.dde.Launcher1")
    Q_PROPERTY(bool Visible READ Visible NOTIFY VisibleChanged)

public:
    explicit LauncherControllerAdaptor(LauncherController *controller);
    bool Visible() const;

public Q_SLOTS:
    void Exit();
    void Hide();
    void Show();
    void ShowByMode(qlonglong mode);
    void Toggle();

Q_SIGNALS:
    void Closed();
    void Shown();
    void VisibleChanged(bool visible);

private:
    LauncherController *m_controller;
};
