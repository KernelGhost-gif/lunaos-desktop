// LunaOS opt-in, session-only clipboard history for Spotlight
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QDateTime>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVector>

class ClipboardService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool enabled READ enabled NOTIFY enabledChanged)
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit ClipboardService(QObject *parent = nullptr);

    bool enabled() const { return m_enabled; }
    QVariantList items() const;

    Q_INVOKABLE void setEnabled(bool enabled);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void copyItem(int index);

signals:
    void enabledChanged();
    void itemsChanged();

private:
    struct Entry {
        QString text;
        QDateTime capturedAt;
    };

    void captureClipboard();
    void pruneExpired();

    QVector<Entry> m_entries;
    QTimer m_expiryTimer;
    bool m_enabled = false;
};
