// LunaOS Local Shell Account & Session Lock Service
// SPDX-License-Identifier: GPL-3.0-only
//
// Uses OpenSSL PKCS5_PBKDF2_HMAC (SHA-256, 310,000 iterations), 16-byte CSPRNG
// salt (RAND_bytes), constant-time verification (CRYPTO_memcmp), strict 0700/0600
// storage permissions, exponential failed-attempt lockout, and memory cleansing
// (OPENSSL_cleanse). Never stores or logs plaintext passwords.
//
// Honest security scope: provides local Wayland shell account management and
// session locking. Production OS login and full-disk-encryption unlock must
// delegate to PAM / systemd-logind / cryptsetup through a privileged auth helper.
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVector>

struct LocalAccount {
    QString username;
    QString displayName;
    bool isAdmin = false;
    QByteArray salt;        // 16 bytes CSPRNG
    QByteArray hash;        // 32 bytes PBKDF2-HMAC-SHA256
    int iterations = 310000;
    int failedAttempts = 0;
    qint64 lockedUntilMs = 0;
};

class AccountService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool needsSetup READ needsSetup NOTIFY accountsChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockStateChanged)
    Q_PROPERTY(QString activeUsername READ activeUsername NOTIFY activeUserChanged)
    Q_PROPERTY(QString activeDisplayName READ activeDisplayName NOTIFY activeUserChanged)
    Q_PROPERTY(bool activeIsAdmin READ activeIsAdmin NOTIFY activeUserChanged)
    Q_PROPERTY(QVariantList accounts READ accounts NOTIFY accountsChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY errorChanged)
    Q_PROPERTY(int lockoutSecondsRemaining READ lockoutSecondsRemaining NOTIFY lockoutTick)
    Q_PROPERTY(bool bypassLockForPreview READ bypassLockForPreview CONSTANT)

public:
    explicit AccountService(QObject *parent = nullptr);

    bool needsSetup() const { return m_accounts.isEmpty(); }
    bool locked() const { return m_locked; }
    QString activeUsername() const { return m_activeUsername; }
    QString activeDisplayName() const;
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
    QString storagePath() const;
    void loadAccounts();
    bool saveAccounts() const;
    int findAccountIndex(const QString &username) const;
    bool deriveHash(const QString &password,
                    const QByteArray &salt,
                    int iterations,
                    QByteArray &outHash) const;
    bool verifyAccountPassword(const LocalAccount &acc, const QString &password) const;
    void setError(const QString &msg);
    void updateLockoutTimer();

    QVector<LocalAccount> m_accounts;
    QString m_activeUsername;
    QString m_selectedLoginUsername;
    QString m_lastError;
    bool m_locked = true;
    bool m_previewBypass = false;
    QTimer m_lockoutTimer;
};
