// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "launchercontroller.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QGuiApplication>
#include <QLoggingCategory>
#include <QProcess>
#include <QQuickWindow>
#include <QTimer>

#include <algorithm>

Q_LOGGING_CATEGORY(logLaunchpad, "org.kde.plasma.launchpad.skyler")

LauncherController &LauncherController::instance()
{
    static LauncherController self;
    return self;
}

LauncherController::LauncherController(QObject *parent)
    : QObject(parent)
{
    m_currentFrame = KSharedConfig::openConfig()->group(QStringLiteral("General"))
                         .readEntry(QStringLiteral("currentFrame"), QStringLiteral("WindowedFrame"));
    if (m_currentFrame != QStringLiteral("FullscreenFrame"))
        m_currentFrame = QStringLiteral("WindowedFrame");

    m_timer = new QTimer(this);
    m_timer->setSingleShot(true);
    m_timer->setInterval(1000);
    connect(m_timer, &QTimer::timeout, this, [this]() {
        if (m_pendingHide) {
            m_pendingHide = false;
            setVisible(false);
        }
    });

    registerDBus();
}

LauncherController::~LauncherController() = default;

void LauncherController::registerDBus()
{
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    const QString ddeService = QStringLiteral("org.deepin.dde.Launcher1");
    const QString kdeService = QStringLiteral("org.kde.plasma.launchpad.skyler");
    QString service = ddeService;
    if (bus.interface()->isServiceRegistered(ddeService))
        service = kdeService;

    if (!bus.registerService(service)) {
        qCWarning(logLaunchpad) << "Could not register D-Bus service" << service << bus.lastError().message();
        return;
    }
    m_adaptor = new LauncherControllerAdaptor(this);
    if (!bus.registerObject(QStringLiteral("/org/deepin/dde/Launcher1"), m_adaptor,
                            QDBusConnection::ExportAdaptors)) {
        qCWarning(logLaunchpad) << "Could not register D-Bus object:" << bus.lastError().message();
    }
    qCInfo(logLaunchpad) << "Registered D-Bus service" << service;
}

bool LauncherController::visible() const
{
    return m_visible;
}

void LauncherController::setVisible(bool visible)
{
    if (m_visible == visible)
        return;
    m_visible = visible;
    m_pendingHide = false;
    m_timer->stop();
    Q_EMIT visibleChanged(visible);
    if (m_adaptor) {
        Q_EMIT m_adaptor->VisibleChanged(visible);
        if (visible)
            Q_EMIT m_adaptor->Shown();
        else
            Q_EMIT m_adaptor->Closed();
    }
}

bool LauncherController::isFullScreenFrame() const
{
    return m_currentFrame == QStringLiteral("FullscreenFrame");
}

QString LauncherController::currentFrame() const
{
    return m_currentFrame;
}

void LauncherController::setCurrentFrame(const QString &frame)
{
    if (frame != QStringLiteral("FullscreenFrame") && frame != QStringLiteral("WindowedFrame"))
        return;
    if (m_currentFrame == frame)
        return;
    m_currentFrame = frame;
    KSharedConfig::openConfig()->group(QStringLiteral("General"))
        .writeEntry(QStringLiteral("currentFrame"), frame);
    Q_EMIT currentFrameChanged();
}

QString LauncherController::currentScreen() const
{
    return m_currentScreen;
}

void LauncherController::setCurrentScreen(const QString &screen)
{
    if (m_currentScreen == screen)
        return;
    m_currentScreen = screen;
    Q_EMIT currentScreenChanged();
}

void LauncherController::hideWithTimer()
{
    if (!m_visible || m_avoidHide)
        return;
    m_pendingHide = true;
    m_timer->start();
}

void LauncherController::setAvoidHide(bool avoidHide)
{
    m_avoidHide = avoidHide;
    if (!avoidHide)
        m_pendingHide = false;
}

void LauncherController::cancelHide()
{
    m_pendingHide = false;
    m_timer->stop();
}

QFont LauncherController::adjustFontWeight(const QFont &f, QFont::Weight weight)
{
    QFont font = f;
    font.setWeight(weight);
    return font;
}

void LauncherController::closeAllPopups()
{
    // Plasma handles popup dismissal when the launcher window deactivates.
    // QML also closes its own folder/context popups on visibleChanged.
}

QQuickItem *LauncherController::windowBackgroundItem(QObject *window) const
{
    auto *quickWindow = qobject_cast<QQuickWindow *>(window);
    if (!quickWindow || !quickWindow->contentItem())
        return nullptr;

    const auto children = quickWindow->contentItem()->childItems();
    for (QQuickItem *child : children) {
        if (child && child->inherits("PlasmaQuick::DialogBackground"))
            return child;
    }
    return nullptr;
}

void LauncherController::showHelp()
{
    // KHelpCenter is the KDE equivalent of com.deepin.Manual.Open.
    QProcess::startDetached(QStringLiteral("khelpcenter"), {QStringLiteral("plasma-workspace")});
}

void LauncherController::setCurrentFrameToWindowedFrame()
{
    setCurrentFrame(QStringLiteral("WindowedFrame"));
}

void LauncherController::toggle()
{
    setVisible(!m_visible);
}

// ─────────────────── D-Bus adaptor ───────────────────

LauncherControllerAdaptor::LauncherControllerAdaptor(LauncherController *controller)
    : QObject(controller)
    , m_controller(controller)
{
    connect(m_controller, &LauncherController::visibleChanged,
            this, &LauncherControllerAdaptor::VisibleChanged);
}

bool LauncherControllerAdaptor::Visible() const
{
    return m_controller->visible();
}

void LauncherControllerAdaptor::Exit()
{
    m_controller->setVisible(false);
}

void LauncherControllerAdaptor::Hide()
{
    m_controller->setVisible(false);
}

void LauncherControllerAdaptor::Show()
{
    m_controller->setVisible(true);
}

void LauncherControllerAdaptor::ShowByMode(qlonglong mode)
{
    m_controller->setCurrentFrame(mode == 0 ? QStringLiteral("FullscreenFrame")
                                            : QStringLiteral("WindowedFrame"));
    m_controller->setVisible(true);
}

void LauncherControllerAdaptor::Toggle()
{
    m_controller->toggle();
}
