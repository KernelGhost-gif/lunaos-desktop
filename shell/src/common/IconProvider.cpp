// LunaOS SVG Icon Image Provider
// SPDX-License-Identifier: GPL-3.0-only

#include "IconProvider.h"

#include <QFile>
#include <QIcon>
#include <QPixmap>
#include <QRegularExpression>

IconProvider::IconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap IconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    // Restrict icon names to simple ASCII identifiers (no path traversal).
    static const QRegularExpression validName(QStringLiteral("^[a-z0-9-]+$"));
    if (!validName.match(id).hasMatch()) {
        return {};
    }

    const QString path = QStringLiteral(":/qt/qml/LunaOS/qml/assets/icons/%1.svg").arg(id);
    if (!QFile::exists(path)) {
        return {};
    }

    const int w = requestedSize.width() > 0 ? requestedSize.width() : 24;
    const int h = requestedSize.height() > 0 ? requestedSize.height() : 24;
    if (size) {
        *size = QSize(w, h);
    }
    return QIcon(path).pixmap(QSize(w, h));
}
