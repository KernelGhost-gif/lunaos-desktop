// LunaOS Linux Account & Session Lock Service
// SPDX-License-Identifier: GPL-3.0-only
//
// Account identities and passwords are managed by Linux user accounts and PAM.
// Privileged account mutations are delegated to a single allow-listed helper.
#pragma once

#include <QObject>
#include <QHash>

class QJsonObject;
#include <QTimer>
#include <QVariantList>
#include <QVector>

struct LocalAccount {
    QString username;
    QString displayName;
    bool isAdmin = false;
    quint32 uid = 0;
};

class AccountService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool needsSetup READ needsSetup NOTIFY accountsChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockStateChanged)
    Q_PROPERTY(QString activeUsername READ activeUsername NOTIFY activeUserChanged)
    Q_PROPERTY(QString activeDisplayName READ activeDisplayName NOTIFY activeUserChanged)
    Q_PROPERTY(QString primaryUsername READ primaryUsername NOTIFY accountsChanged)
    Q_PROPERTY(bool activeIsAdmin READ activeIsAdmin NOTIFY activeUserChanged)
    Q_PROPERTY(QVariantList accounts READ accounts NOTIFY accountsChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY errorChanged)
    Q_PROPERTY(int lockoutSecondsRemaining READ lockoutSecondsRemaining NOTIFY lockoutTick)
    Q_PROPERTY(bool bypassLockForPreview READ bypassLockForPreview CONSTANT)

public:
    explicit AccountService(QObject *parent = nullptr);

    bool needsSetup() const;
    bool locked() const { return m_locked; }
    QString activeUsername() const { return m_activeUsername; }
    QString activeDisplayName() const;
    QString primaryUsername() const;
    bool activeIsAdmin() const;
    QVariantList accounts() const;
    QString lastError() const { return m_lastError; }
    int lockoutSecondsRemaining() const;
    bool bypassLockForPreview() const { return m_previewBypass; }

    void setPreviewBypass(bool bypass);
    void setSelectedLoginUsername(const QString &username);

    Q_INVOKABLE bool createInitialAccount(const QString &displayName,
                                          const QString &username,
                                          const QString &password,
                                          const QString &confirmPassword);
    Q_INVOKABLE bool addAccount(const QString &adminPassword,
                                const QString &displayName,
                                const QString &username,
                                const QString &password,
                                bool makeAdmin);
    Q_INVOKABLE bool deleteAccount(const QString &adminPassword,
                                   const QString &username);
    Q_INVOKABLE bool changePassword(const QString &currentPassword,
                                    const QString &newPassword,
                                    const QString &confirmPassword);
    Q_INVOKABLE bool login(const QString &username, const QString &password);
    Q_INVOKABLE void lockSession();
    Q_INVOKABLE void clearError();
    Q_INVOKABLE int passwordStrength(const QString &password) const;
    Q_INVOKABLE int remainingLockoutFor(const QString &username) const;

signals:
    void accountsChanged();
    void lockStateChanged();
    void activeUserChanged();
    void errorChanged();
    void lockoutTick();

private:
    void loadAccounts();
    int findAccountIndex(const QString &username) const;
    bool runAccountHelper(const QJsonObject &request, QString *errorMessage = nullptr) const;
    bool authenticatePam(const QString &username, const QString &password) const;
    bool isAdminUser(const QString &username) const;
    void setError(const QString &msg);
    void updateLockoutTimer();

    struct LoginLockout {
        int failedAttempts = 0;
        qint64 lockedUntilMs = 0;
    };

    QVector<LocalAccount> m_accounts;
    QHash<QString, LoginLockout> m_loginLockouts;
    QString m_activeUsername;
    QString m_selectedLoginUsername;
    QString m_lastError;
    bool m_locked = true;
    bool m_previewBypass = false;
    QTimer m_lockoutTimer;
};
