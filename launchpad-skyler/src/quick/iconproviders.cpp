// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "iconproviders.h"

#include <KIconLoader>

#include <QCache>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QImage>
#include <QMutex>
#include <QMutexLocker>
#include <QPainter>
#include <QUrl>

namespace {
QMutex s_iconCacheMutex;
QCache<QString, QPixmap> s_iconCache(1024);
}

static QPixmap fitToTarget(const QPixmap &pixmap, const QSize &target)
{
    if (pixmap.isNull())
        return {};
    // Never upscale a raster icon: an upscaled small pixmap is exactly what
    // made the Frequently Used grid look blurry. Let QML downscale the native
    // (largest available) pixmap instead.
    if (pixmap.width() <= target.width() && pixmap.height() <= target.height())
        return pixmap;
    return pixmap.scaled(target, Qt::KeepAspectRatio, Qt::SmoothTransformation);
}

static QPixmap loadIconFile(const QString &path, const QSize &target)
{
    if (path.isEmpty())
        return {};
    const QString lower = path.toLower();
    if (lower.endsWith(QStringLiteral(".svg")) || lower.endsWith(QStringLiteral(".svgz"))) {
        // Scalable icons can be rendered at the requested resolution; render
        // at least 2x the target when the target is small so the downscale
        // stays crisp on HiDPI screens.
        QIcon icon(path);
        if (!icon.isNull()) {
            const int side = qMax(qMax(target.width(), target.height()), 256);
            const QPixmap rendered = icon.pixmap(QSize(side, side));
            if (!rendered.isNull())
                return fitToTarget(rendered, target);
        }
    }
    QPixmap native(path);
    if (!native.isNull())
        return fitToTarget(native, target);
    QIcon icon(path);
    if (!icon.isNull())
        return fitToTarget(icon.pixmap(target), target);
    return {};
}

static QPixmap resolveIcon(const QString &name, const QSize &size, bool dark)
{
    if (name.isEmpty() || !size.isValid())
        return {};

    QString base = name;
    bool useDark = dark;
    if (base.endsWith(QStringLiteral("-dark"))) {
        useDark = true;
        base.chop(5);
    }
    const QString suffix = useDark ? QStringLiteral("-dark") : QString();

    // 1. Bundled icons extracted from the upstream DDE .dci assets.
    QPixmap pixmap(QStringLiteral(":/icons/") + base + suffix + QStringLiteral(".png"));
    if (pixmap.isNull())
        pixmap = QPixmap(QStringLiteral(":/icons/") + base + QStringLiteral(".png"));
    if (!pixmap.isNull()) {
        return fitToTarget(pixmap, size);
    }

    // 2. Absolute icon paths (AppImage, custom .desktop files, ...). QML's
    //    image provider URL uses a double slash for these, so the leading
    //    slash is part of the file name and must be preserved.
    const QFileInfo fileInfo(base);
    if (fileInfo.isAbsolute() && fileInfo.isFile()) {
        const QPixmap fromFile = loadIconFile(base, size);
        if (!fromFile.isNull())
            return fromFile;
    }

    // 3. Icon theme lookup. Ask for the largest available source (SVG or the
    //    biggest PNG size) and downscale to the requested size.
    const int iconSize = qMax(size.width(), size.height());
    const QString iconPath = KIconLoader::global()->iconPath(base, -iconSize, true);
    if (!iconPath.isEmpty()) {
        const QPixmap fromTheme = loadIconFile(iconPath, size);
        if (!fromTheme.isNull())
            return fromTheme;
    }
    QPixmap themed = KIconLoader::global()->loadIcon(base, KIconLoader::NoGroup,
                                                     iconSize, KIconLoader::DefaultState,
                                                     QStringList(), nullptr, true);
    if (!themed.isNull())
        return fitToTarget(themed, size);

    // 4. QIcon fallbacks (name with any dark suffix first, then generic).
    QIcon icon = QIcon::fromTheme(name);
    if (icon.isNull())
        icon = QIcon::fromTheme(base);
    if (icon.isNull())
        icon = QIcon::fromTheme(QStringLiteral("application-x-desktop"));
    if (icon.isNull())
        icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
    return fitToTarget(icon.pixmap(size), size);
}

// Decode the provider id: QML appends "?dark" for dark-theme/selected icons.
// The QQuickImageProvider receives the part after "image://launchpad-icon/".
static QString decodeIconId(const QString &id, bool *dark)
{
    QString raw = id;
    bool useDark = false;
    const int queryPos = raw.indexOf(QLatin1Char('?'));
    if (queryPos >= 0) {
        useDark = raw.mid(queryPos + 1).contains(QStringLiteral("dark"), Qt::CaseInsensitive);
        raw.truncate(queryPos);
    }
    raw = QUrl::fromPercentEncoding(raw.toUtf8());

    // Theme names arrive without a leading slash, absolute file paths with
    // one. QUrl::path() used to add/keep a slash and broke both lookups.
    if (raw.startsWith(QLatin1Char('/'))) {
        if (QFileInfo::exists(raw)) {
            // Keep the leading slash for the absolute file path.
        } else {
            while (raw.startsWith(QLatin1Char('/')))
                raw.remove(0, 1);
        }
    }
    if (dark)
        *dark = useDark;
    return raw;
}

LauncherIconProvider::LauncherIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap LauncherIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    bool dark = false;
    const QString name = decodeIconId(id, &dark);
    const QSize target = requestedSize.isValid() ? requestedSize : QSize(64, 64);
    const QString cacheKey = name + QLatin1Char('|') + QString::number(target.width()) + QLatin1Char('x')
        + QString::number(target.height()) + (dark ? QStringLiteral("|d") : QStringLiteral("|l"));
    {
        QMutexLocker locker(&s_iconCacheMutex);
        if (const QPixmap *cached = s_iconCache.object(cacheKey)) {
            if (size)
                *size = cached->size();
            return *cached;
        }
    }
    QPixmap pix = resolveIcon(name, target, dark);
    if (!pix.isNull()) {
        QMutexLocker locker(&s_iconCacheMutex);
        s_iconCache.insert(cacheKey, new QPixmap(pix), 1);
    }
    if (size)
        *size = pix.size();
    return pix;
}

LauncherFolderIconProvider::LauncherFolderIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap LauncherFolderIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    constexpr int iconPerRow = 2;
    const QSize preferred = requestedSize.isValid() ? requestedSize : QSize(64, 64);
    const int padding = qMax(4, preferred.width() / 10);
    const int iconSize = (preferred.width() - padding * (iconPerRow + 1)) / iconPerRow;
    const int spacing = padding;

    QPixmap result(preferred);
    result.fill(Qt::transparent);
    QPainter painter(&result);
    painter.setRenderHint(QPainter::Antialiasing, true);
    painter.setBrush(QBrush(QColor(255, 255, 255, 40)));
    painter.setPen(QColor(255, 255, 255, 30));
    const qreal radius = preferred.width() / 6.0;
    painter.drawRoundedRect(result.rect().adjusted(1, 1, -1, -1), radius, radius);

    const QStringList ids = id.split(QLatin1Char(':'));
    int idx = 0;
    for (const QString &iconName : ids) {
        const int row = idx / iconPerRow;
        const int col = idx % iconPerRow;
        const QRect rect(padding + col * (iconSize + spacing),
                         padding + row * (iconSize + spacing),
                         iconSize, iconSize);
        painter.drawPixmap(rect, resolveIcon(iconName, QSize(iconSize, iconSize), false));
        if (++idx >= 4)
            break;
    }
    painter.end();
    if (size)
        *size = result.size();
    return result;
}
