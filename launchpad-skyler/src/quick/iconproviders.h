// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QQuickImageProvider>

// Resolves built-in icons extracted from upstream .dci assets first, then
// falls back to the XDG icon theme. Supports `?dark` for dark-theme variants.
class LauncherIconProvider : public QQuickImageProvider
{
public:
    LauncherIconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};

// Draws the translucent rounded folder with up to four 2x2 child app icons.
class LauncherFolderIconProvider : public QQuickImageProvider
{
public:
    LauncherFolderIconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};
