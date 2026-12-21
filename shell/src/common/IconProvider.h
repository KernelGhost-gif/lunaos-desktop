// LunaOS SVG Icon Image Provider (image://lunaos-icons/<name>)
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QQuickImageProvider>
#include <QString>

class IconProvider final : public QQuickImageProvider {
public:
    IconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};
