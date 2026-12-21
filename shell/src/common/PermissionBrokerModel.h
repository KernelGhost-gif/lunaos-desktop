// LunaOS Permission Broker UI Model (mirrors luna-portald / luna-egressd state)
// SPDX-License-Identifier: GPL-3.0-only
//
// NOTE: Holds display-only sample entries until wired to the authenticated
// Unix-domain socket broker. UI actions never forge kernel authorization tokens.
#pragma once

#include <QAbstractListModel>
#include <QString>
#include <QVariantList>
#include <QVector>

struct GrantRecord {
    QString id;
    QString appName;
    QString appId;
    QString publisher;
    bool verified = false;
    QString digest;
    QString tier;
    QString resource;
    QString resourceKind;
    QString scope;      // "Once" or "ThisSession"
    QString status;     // "Active" or "Revoked"
    bool capturing = false;
    int pid = 0;
};

class PermissionBrokerModel final : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int activeGrantCount READ activeGrantCount NOTIFY summaryChanged)
    Q_PROPERTY(int activeCaptureCount READ activeCaptureCount NOTIFY summaryChanged)
    Q_PROPERTY(bool micActive READ micActive NOTIFY summaryChanged)
    Q_PROPERTY(bool cameraActive READ cameraActive NOTIFY summaryChanged)
    Q_PROPERTY(bool screenActive READ screenActive NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList auditEvents READ auditEvents NOTIFY auditChanged)
    Q_PROPERTY(QVariantList egressRules READ egressRules CONSTANT)
    Q_PROPERTY(QVariantList sandboxes READ sandboxes CONSTANT)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        AppNameRole,
        AppIdRole,
        PublisherRole,
        VerifiedRole,
        DigestRole,
        TierRole,
        ResourceRole,
        ResourceKindRole,
        ScopeRole,
        StatusRole,
        CapturingRole,
        PidRole,
    };

    explicit PermissionBrokerModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int activeGrantCount() const;
    int activeCaptureCount() const;
    bool micActive() const;
    bool cameraActive() const;
    bool screenActive() const;
    QVariantList auditEvents() const { return m_auditEvents; }
    QVariantList egressRules() const { return m_egressRules; }
    QVariantList sandboxes() const { return m_sandboxes; }

    Q_INVOKABLE void revokeGrant(const QString &grantId);
    Q_INVOKABLE void stopCaptureKind(const QString &kind);
    Q_INVOKABLE void recordPromptDecision(const QString &appId,
                                          const QString &resource,
                                          const QString &scope,
                                          bool allowed);

signals:
    void summaryChanged();
    void auditChanged();

private:
    void appendAudit(const QString &event, const QString &tone, const QString &detail);
    bool hasActiveCapture(const QString &kind) const;

    QVector<GrantRecord> m_grants;
    QVariantList m_auditEvents;
    QVariantList m_egressRules;
    QVariantList m_sandboxes;
};
