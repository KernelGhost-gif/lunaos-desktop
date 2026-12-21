// LunaOS opt-in, session-only clipboard history for Spotlight
// SPDX-License-Identifier: GPL-3.0-only

#include "ClipboardService.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QMimeData>
#include <QSettings>
#include <QVariantMap>

#include <algorithm>

namespace {
constexpr int kMaximumEntries = 30;
constexpr int kMaximumTextLength = 4096;
constexpr qint64 kRetentionMilliseconds = 8LL * 60LL * 60LL * 1000LL;
}

ClipboardService::ClipboardService(QObject *parent)
    : QObject(parent)
{
    m_enabled = QSettings().value(QStringLiteral("spotlight/clipboardHistoryEnabled"), false).toBool();

    if (QClipboard *clipboard = QGuiApplication::clipboard()) {
        connect(clipboard, &QClipboard::dataChanged, this, &ClipboardService::captureClipboard);
    }

    m_expiryTimer.setInterval(60 * 1000);
    connect(&m_expiryTimer, &QTimer::timeout, this, &ClipboardService::pruneExpired);
    m_expiryTimer.start();
}

QVariantList ClipboardService::items() const
{
    QVariantList result;
    result.reserve(m_entries.size());

    for (const Entry &entry : m_entries) {
        const QString preview = entry.text.simplified();
        result.append(QVariantMap{
            { QStringLiteral("title"), preview.left(180) },
            { QStringLiteral("sub"), entry.capturedAt.toLocalTime().toString(QStringLiteral("HH:mm")) },
            { QStringLiteral("badge"), QStringLiteral("CLIP") },
            { QStringLiteral("kind"), QStringLiteral("clipboard") }
        });
    }

    return result;
}

void ClipboardService::setEnabled(bool enabled)
{
    if (m_enabled == enabled) {
        return;
    }

    m_enabled = enabled;
    QSettings().setValue(QStringLiteral("spotlight/clipboardHistoryEnabled"), m_enabled);

    if (!m_enabled) {
        m_entries.clear();
        emit itemsChanged();
    }

    emit enabledChanged();
}

void ClipboardService::clear()
{
    if (m_entries.isEmpty()) {
        return;
    }
    m_entries.clear();
    emit itemsChanged();
}

void ClipboardService::copyItem(int index)
{
    if (index < 0 || index >= m_entries.size()) {
        return;
    }

    if (QClipboard *clipboard = QGuiApplication::clipboard()) {
        clipboard->setText(m_entries.at(index).text, QClipboard::Clipboard);
    }
}

void ClipboardService::captureClipboard()
{
    if (!m_enabled) {
        return;
    }

    const QClipboard *clipboard = QGuiApplication::clipboard();
    if (!clipboard) {
        return;
    }

    const QMimeData *mimeData = clipboard->mimeData(QClipboard::Clipboard);
    if (!mimeData || !mimeData->hasText()) {
        return;
    }

    const QString text = mimeData->text();
    if (text.trimmed().isEmpty() || text.size() > kMaximumTextLength) {
        return;
    }

    if (!m_entries.isEmpty() && m_entries.constFirst().text == text) {
        return;
    }

    const auto duplicate = std::find_if(m_entries.begin(), m_entries.end(),
        [&text](const Entry &entry) { return entry.text == text; });
    if (duplicate != m_entries.end()) {
        m_entries.erase(duplicate);
    }

    m_entries.prepend(Entry{text, QDateTime::currentDateTimeUtc()});
    while (m_entries.size() > kMaximumEntries) {
        m_entries.removeLast();
    }

    emit itemsChanged();
}

void ClipboardService::pruneExpired()
{
    const QDateTime cutoff = QDateTime::currentDateTimeUtc().addMSecs(-kRetentionMilliseconds);
    const auto oldSize = m_entries.size();
    m_entries.erase(std::remove_if(m_entries.begin(), m_entries.end(),
        [&cutoff](const Entry &entry) { return entry.capturedAt < cutoff; }), m_entries.end());

    if (m_entries.size() != oldSize) {
        emit itemsChanged();
    }
}
