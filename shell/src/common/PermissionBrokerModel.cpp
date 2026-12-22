// LunaOS Permission Broker UI Model
// SPDX-License-Identifier: GPL-3.0-only

#include "PermissionBrokerModel.h"

#include <QDateTime>
#include <QVariantMap>

PermissionBrokerModel::PermissionBrokerModel(QObject *parent)
    : QAbstractListModel(parent)
{
    // Starts empty: no fake grants, no fake active mic/camera/screen captures,
    // and no fabricated audit entries. Populated only by real broker events.
}

int PermissionBrokerModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : static_cast<int>(m_grants.size());
}

QVariant PermissionBrokerModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_grants.size()) {
        return {};
    }
    const auto &g = m_grants.at(index.row());
    switch (role) {
    case IdRole: return g.id;
    case AppNameRole: return g.appName;
    case AppIdRole: return g.appId;
    case PublisherRole: return g.publisher;
    case VerifiedRole: return g.verified;
    case DigestRole: return g.digest;
    case TierRole: return g.tier;
    case ResourceRole: return g.resource;
    case ResourceKindRole: return g.resourceKind;
    case ScopeRole: return g.scope;
    case StatusRole: return g.status;
    case CapturingRole: return g.capturing;
    case PidRole: return g.pid;
    default: return {};
    }
}

QHash<int, QByteArray> PermissionBrokerModel::roleNames() const
{
    return {
        { IdRole, "grantId" },
        { AppNameRole, "appName" },
        { AppIdRole, "appId" },
        { PublisherRole, "publisher" },
        { VerifiedRole, "verified" },
        { DigestRole, "digest" },
        { TierRole, "tier" },
        { ResourceRole, "resource" },
        { ResourceKindRole, "resourceKind" },
        { ScopeRole, "scope" },
        { StatusRole, "status" },
        { CapturingRole, "capturing" },
        { PidRole, "pid" },
    };
}

int PermissionBrokerModel::activeGrantCount() const
{
    int count = 0;
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active")) {
            ++count;
        }
    }
    return count;
}

int PermissionBrokerModel::activeCaptureCount() const
{
    int count = 0;
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active") && g.capturing) {
            ++count;
        }
    }
    return count;
}

bool PermissionBrokerModel::hasActiveCapture(const QString &kind) const
{
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active") && g.capturing && g.resourceKind == kind) {
            return true;
        }
    }
    return false;
}

bool PermissionBrokerModel::micActive() const { return hasActiveCapture(QStringLiteral("microphone")); }
bool PermissionBrokerModel::cameraActive() const { return hasActiveCapture(QStringLiteral("camera")); }
bool PermissionBrokerModel::screenActive() const { return hasActiveCapture(QStringLiteral("screen")); }

void PermissionBrokerModel::revokeGrant(const QString &grantId)
{
    for (int i = 0; i < m_grants.size(); ++i) {
        auto &g = m_grants[i];
        if (g.id == grantId && g.status == QStringLiteral("Active")) {
            g.status = QStringLiteral("Revoked");
            g.capturing = false;
            const QModelIndex idx = index(i, 0);
            emit dataChanged(idx, idx, { StatusRole, CapturingRole });
            appendAudit(QStringLiteral("portal_grant_revoked"), QStringLiteral("danger"),
                        g.appId + QStringLiteral(" · ") + g.resource + QStringLiteral(" · channel closed"));
            emit summaryChanged();
            return;
        }
    }
}

void PermissionBrokerModel::stopCaptureKind(const QString &kind)
{
    bool changed = false;
    for (int i = 0; i < m_grants.size(); ++i) {
        auto &g = m_grants[i];
        if (g.status == QStringLiteral("Active") && g.capturing && g.resourceKind == kind) {
            g.status = QStringLiteral("Revoked");
            g.capturing = false;
            const QModelIndex idx = index(i, 0);
            emit dataChanged(idx, idx, { StatusRole, CapturingRole });
            appendAudit(QStringLiteral("portal_grant_revoked"), QStringLiteral("danger"),
                        g.appId + QStringLiteral(" · ") + kind + QStringLiteral(" stopped from menu bar"));
            changed = true;
        }
    }
    if (changed) {
        emit summaryChanged();
    }
}

void PermissionBrokerModel::recordPromptDecision(const QString &appId,
                                                 const QString &resource,
                                                 const QString &scope,
                                                 bool allowed)
{
    if (!allowed) {
        appendAudit(QStringLiteral("portal_grant_denied"), QStringLiteral("warn"),
                    appId + QStringLiteral(" · ") + resource + QStringLiteral(" denied by user"));
        return;
    }

    const QString id = QStringLiteral("g-%1").arg(QDateTime::currentMSecsSinceEpoch());
    const QString kind = m_pendingRequest.value(QStringLiteral("resourceKind"), QStringLiteral("other")).toString();
    const QString appName = m_pendingRequest.value(QStringLiteral("appName"), appId).toString();
    const QString publisher = m_pendingRequest.value(QStringLiteral("publisher"), QStringLiteral("Unverified")).toString();
    const bool verified = m_pendingRequest.value(QStringLiteral("verified"), false).toBool();
    const QString digest = m_pendingRequest.value(QStringLiteral("digest")).toString();
    const bool captures = (kind == QStringLiteral("microphone") || kind == QStringLiteral("camera") || kind == QStringLiteral("screen"));

    beginInsertRows(QModelIndex(), 0, 0);
    m_grants.prepend({
        id, appName, appId, publisher, verified,
        digest, QStringLiteral("standard"), resource,
        kind, scope, QStringLiteral("Active"), captures, 0
    });
    endInsertRows();
    appendAudit(QStringLiteral("portal_grant_issued"), QStringLiteral("ok"),
                appId + QStringLiteral(" · ") + resource + QStringLiteral(" · scope=") + scope);
    clearPendingRequest();
    emit summaryChanged();
}

void PermissionBrokerModel::clearPendingRequest()
{
    if (!m_pendingRequest.isEmpty()) {
        m_pendingRequest.clear();
        emit pendingChanged();
    }
}

void PermissionBrokerModel::appendAudit(const QString &event, const QString &tone, const QString &detail)
{
    m_auditEvents.prepend(QVariantMap{
        { "time", QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss")) },
        { "event", event },
        { "tone", tone },
        { "detail", detail },
    });
    while (m_auditEvents.size() > 30) {
        m_auditEvents.removeLast();
    }
    emit auditChanged();
}
