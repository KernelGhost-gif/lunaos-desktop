// LunaOS Local Shell Account & Session Lock Service
// SPDX-License-Identifier: GPL-3.0-only

#include "AccountService.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>

#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/rand.h>

namespace {
constexpr int kSaltBytes = 16;
constexpr int kHashBytes = 32;
constexpr int kPbkdf2Iterations = 310000;
constexpr int kMinPasswordLen = 8;
constexpr int kMaxFreeAttempts = 5;
constexpr qint64 kBaseLockoutMs = 30000;

QString normalizeUsername(const QString &raw)
{
    return raw.trimmed().toLower();
}

bool isValidUsername(const QString &u)
{
    static const QRegularExpression re(QStringLiteral("^[a-z][a-z0-9._-]{1,31}$"));
    return re.match(u).hasMatch();
}

void cleanseUtf8(QByteArray &buf)
{
    if (!buf.isEmpty()) {
        OPENSSL_cleanse(buf.data(), static_cast<size_t>(buf.size()));
        buf.clear();
    }
}
} // namespace

AccountService::AccountService(QObject *parent)
    : QObject(parent)
{
    m_lockoutTimer.setInterval(1000);
    connect(&m_lockoutTimer, &QTimer::timeout, this, [this] {
        emit lockoutTick();
        if (lockoutSecondsRemaining() <= 0) {
            m_lockoutTimer.stop();
        }
    });

    loadAccounts();
    m_locked = true;
}

QString AccountService::storagePath() const
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    const QString dirPath = (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.config") : base)
        + QStringLiteral("/lunaos");
    return dirPath + QStringLiteral("/accounts.json");
}

void AccountService::setPreviewBypass(bool bypass)
{
    m_previewBypass = bypass;
    if (bypass) {
        m_locked = false;
        emit lockStateChanged();
    }
}

void AccountService::setSelectedLoginUsername(const QString &username)
{
    m_selectedLoginUsername = normalizeUsername(username);
    emit lockoutTick();
    updateLockoutTimer();
}

QString AccountService::activeDisplayName() const
{
    const int idx = findAccountIndex(m_activeUsername);
    return idx >= 0 ? m_accounts.at(idx).displayName : QStringLiteral("Signed Out");
}

bool AccountService::activeIsAdmin() const
{
    const int idx = findAccountIndex(m_activeUsername);
    return idx >= 0 && m_accounts.at(idx).isAdmin;
}

QVariantList AccountService::accounts() const
{
    QVariantList out;
    out.reserve(m_accounts.size());
    for (const auto &acc : m_accounts) {
        out.push_back(QVariantMap{
            { "username", acc.username },
            { "displayName", acc.displayName },
            { "isAdmin", acc.isAdmin },
            { "initials", acc.displayName.isEmpty()
                ? acc.username.left(2).toUpper()
                : acc.displayName.left(1).toUpper() },
        });
    }
    return out;
}

int AccountService::findAccountIndex(const QString &username) const
{
    const QString u = normalizeUsername(username);
    for (int i = 0; i < m_accounts.size(); ++i) {
        if (m_accounts.at(i).username == u) {
            return i;
        }
    }
    return -1;
}

int AccountService::remainingLockoutFor(const QString &username) const
{
    const int idx = findAccountIndex(username);
    if (idx < 0) return 0;
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const qint64 delta = m_accounts.at(idx).lockedUntilMs - now;
    return delta > 0 ? static_cast<int>((delta + 999) / 1000) : 0;
}

int AccountService::lockoutSecondsRemaining() const
{
    if (!m_selectedLoginUsername.isEmpty()) {
        return remainingLockoutFor(m_selectedLoginUsername);
    }
    int maxSec = 0;
    for (const auto &acc : m_accounts) {
        maxSec = qMax(maxSec, remainingLockoutFor(acc.username));
    }
    return maxSec;
}

void AccountService::updateLockoutTimer()
{
    if (lockoutSecondsRemaining() > 0 && !m_lockoutTimer.isActive()) {
        m_lockoutTimer.start();
    }
}

void AccountService::setError(const QString &msg)
{
    if (m_lastError != msg) {
        m_lastError = msg;
        emit errorChanged();
    }
}

void AccountService::clearError()
{
    setError(QString());
}

int AccountService::passwordStrength(const QString &password) const
{
    // Returns 0..4 (0 empty/weak, 4 strong)
    if (password.isEmpty()) return 0;
    int score = 0;
    if (password.length() >= 8) ++score;
    if (password.length() >= 12) ++score;
    bool hasUpper = false, hasLower = false, hasDigit = false, hasSymbol = false;
    for (QChar ch : password) {
        if (ch.isUpper()) hasUpper = true;
        else if (ch.isLower()) hasLower = true;
        else if (ch.isDigit()) hasDigit = true;
        else hasSymbol = true;
    }
    const int classes = (hasUpper ? 1 : 0) + (hasLower ? 1 : 0) + (hasDigit ? 1 : 0) + (hasSymbol ? 1 : 0);
    if (classes >= 2) ++score;
    if (classes >= 3 && password.length() >= 10) ++score;
    return qBound(0, score, 4);
}

bool AccountService::deriveHash(const QString &password,
                                const QByteArray &salt,
                                int iterations,
                                QByteArray &outHash) const
{
    if (salt.size() != kSaltBytes || iterations < 100000) {
        return false;
    }
    QByteArray pw = password.toUtf8();
    outHash.resize(kHashBytes);
    const int ok = PKCS5_PBKDF2_HMAC(
        pw.constData(),
        pw.size(),
        reinterpret_cast<const unsigned char *>(salt.constData()),
        salt.size(),
        iterations,
        EVP_sha256(),
        outHash.size(),
        reinterpret_cast<unsigned char *>(outHash.data()));
    cleanseUtf8(pw);
    return ok == 1;
}

bool AccountService::verifyAccountPassword(const LocalAccount &acc, const QString &password) const
{
    QByteArray candidate;
    if (!deriveHash(password, acc.salt, acc.iterations, candidate)) {
        return false;
    }
    const bool match = (candidate.size() == acc.hash.size())
        && (CRYPTO_memcmp(candidate.constData(), acc.hash.constData(), static_cast<size_t>(acc.hash.size())) == 0);
    cleanseUtf8(candidate);
    return match;
}

void AccountService::loadAccounts()
{
    m_accounts.clear();
    QFile f(storagePath());
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) return;
    const QJsonArray arr = doc.object().value(QStringLiteral("accounts")).toArray();
    for (const QJsonValue &v : arr) {
        if (!v.isObject()) continue;
        const QJsonObject o = v.toObject();
        LocalAccount acc;
        acc.username = normalizeUsername(o.value(QStringLiteral("username")).toString());
        acc.displayName = o.value(QStringLiteral("displayName")).toString().trimmed();
        acc.isAdmin = o.value(QStringLiteral("isAdmin")).toBool(false);
        acc.salt = QByteArray::fromBase64(o.value(QStringLiteral("salt")).toString().toLatin1());
        acc.hash = QByteArray::fromBase64(o.value(QStringLiteral("hash")).toString().toLatin1());
        acc.iterations = o.value(QStringLiteral("iterations")).toInt(kPbkdf2Iterations);
        acc.failedAttempts = qMax(0, o.value(QStringLiteral("failedAttempts")).toInt(0));
        acc.lockedUntilMs = static_cast<qint64>(o.value(QStringLiteral("lockedUntilMs")).toDouble(0));
        if (isValidUsername(acc.username) && acc.salt.size() == kSaltBytes && acc.hash.size() == kHashBytes) {
            m_accounts.push_back(acc);
        }
    }
}

bool AccountService::saveAccounts() const
{
    const QString path = storagePath();
    const QString dirPath = QFileInfo(path).absolutePath();
    QDir().mkpath(dirPath);
    QFile::setPermissions(dirPath,
        QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);

    QJsonArray arr;
    for (const auto &acc : m_accounts) {
        arr.append(QJsonObject{
            { "username", acc.username },
            { "displayName", acc.displayName },
            { "isAdmin", acc.isAdmin },
            { "salt", QString::fromLatin1(acc.salt.toBase64()) },
            { "hash", QString::fromLatin1(acc.hash.toBase64()) },
            { "iterations", acc.iterations },
            { "failedAttempts", acc.failedAttempts },
            { "lockedUntilMs", static_cast<double>(acc.lockedUntilMs) },
        });
    }

    const QByteArray payload = QJsonDocument(QJsonObject{
        { "schema_version", 1 },
        { "kdf", QStringLiteral("pbkdf2-hmac-sha256") },
        { "accounts", arr },
    }).toJson(QJsonDocument::Indented);

    const QString tmpPath = path + QStringLiteral(".tmp");
    QFile tmp(tmpPath);
    if (!tmp.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    tmp.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    const qint64 written = tmp.write(payload);
    tmp.flush();
    tmp.close();
    if (written != payload.size()) {
        QFile::remove(tmpPath);
        return false;
    }
    QFile::remove(path);
    if (!QFile::rename(tmpPath, path)) {
        QFile::remove(tmpPath);
        return false;
    }
    QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner);
    return true;
}

bool AccountService::createInitialAccount(const QString &displayName,
                                          const QString &username,
                                          const QString &password,
                                          const QString &confirmPassword)
{
    clearError();
    if (!m_accounts.isEmpty()) {
        setError(QStringLiteral("An account already exists. Use Settings to add another."));
        return false;
    }
    const QString disp = displayName.trimmed();
    const QString user = normalizeUsername(username);
    if (disp.isEmpty()) {
        setError(QStringLiteral("Display name is required."));
        return false;
    }
    if (!isValidUsername(user)) {
        setError(QStringLiteral("Username must start with a letter and be 2–32 lowercase letters, numbers, '.', '_', or '-'."));
        return false;
    }
    if (password.length() < kMinPasswordLen) {
        setError(QStringLiteral("Password must be at least 8 characters."));
        return false;
    }
    if (password != confirmPassword) {
        setError(QStringLiteral("Passwords do not match."));
        return false;
    }

    QByteArray salt(kSaltBytes, 0);
    if (RAND_bytes(reinterpret_cast<unsigned char *>(salt.data()), salt.size()) != 1) {
        setError(QStringLiteral("CSPRNG failure generating salt."));
        return false;
    }
    QByteArray hash;
    if (!deriveHash(password, salt, kPbkdf2Iterations, hash)) {
        setError(QStringLiteral("Failed to derive password key."));
        return false;
    }

    LocalAccount acc;
    acc.username = user;
    acc.displayName = disp;
    acc.isAdmin = true;
    acc.salt = salt;
    acc.hash = hash;
    acc.iterations = kPbkdf2Iterations;
    m_accounts.push_back(acc);

    if (!saveAccounts()) {
        m_accounts.clear();
        setError(QStringLiteral("Could not save account securely."));
        return false;
    }
    m_activeUsername = user;
    m_locked = false;
    emit accountsChanged();
    emit activeUserChanged();
    emit lockStateChanged();
    return true;
}

bool AccountService::addAccount(const QString &adminPassword,
                                const QString &displayName,
                                const QString &username,
                                const QString &password,
                                bool makeAdmin)
{
    clearError();
    const int adminIdx = findAccountIndex(m_activeUsername);
    if (adminIdx < 0 || !m_accounts.at(adminIdx).isAdmin) {
        setError(QStringLiteral("Only an administrator account can add new users."));
        return false;
    }
    if (!verifyAccountPassword(m_accounts.at(adminIdx), adminPassword)) {
        setError(QStringLiteral("Administrator password is incorrect."));
        return false;
    }
    const QString disp = displayName.trimmed();
    const QString user = normalizeUsername(username);
    if (disp.isEmpty() || !isValidUsername(user)) {
        setError(QStringLiteral("Enter a valid display name and username."));
        return false;
    }
    if (findAccountIndex(user) >= 0) {
        setError(QStringLiteral("That username already exists."));
        return false;
    }
    if (password.length() < kMinPasswordLen) {
        setError(QStringLiteral("Password must be at least 8 characters."));
        return false;
    }

    QByteArray salt(kSaltBytes, 0);
    if (RAND_bytes(reinterpret_cast<unsigned char *>(salt.data()), salt.size()) != 1) {
        setError(QStringLiteral("CSPRNG failure generating salt."));
        return false;
    }
    QByteArray hash;
    if (!deriveHash(password, salt, kPbkdf2Iterations, hash)) {
        setError(QStringLiteral("Failed to derive password key."));
        return false;
    }

    m_accounts.push_back({ user, disp, makeAdmin, salt, hash, kPbkdf2Iterations, 0, 0 });
    if (!saveAccounts()) {
        m_accounts.pop_back();
        setError(QStringLiteral("Could not save new account."));
        return false;
    }
    emit accountsChanged();
    return true;
}

bool AccountService::deleteAccount(const QString &adminPassword, const QString &username)
{
    clearError();
    const int adminIdx = findAccountIndex(m_activeUsername);
    if (adminIdx < 0 || !m_accounts.at(adminIdx).isAdmin) {
        setError(QStringLiteral("Only an administrator account can remove users."));
        return false;
    }
    const QString target = normalizeUsername(username);
    if (target == m_activeUsername) {
        setError(QStringLiteral("Cannot remove the currently signed-in account."));
        return false;
    }
    if (!verifyAccountPassword(m_accounts.at(adminIdx), adminPassword)) {
        setError(QStringLiteral("Administrator password is incorrect."));
        return false;
    }
    const int idx = findAccountIndex(target);
    if (idx < 0) {
        setError(QStringLiteral("Account not found."));
        return false;
    }
    const LocalAccount removed = m_accounts.takeAt(idx);
    if (!saveAccounts()) {
        m_accounts.insert(idx, removed);
        setError(QStringLiteral("Could not update account store."));
        return false;
    }
    emit accountsChanged();
    return true;
}

bool AccountService::changePassword(const QString &currentPassword,
                                    const QString &newPassword,
                                    const QString &confirmPassword)
{
    clearError();
    const int idx = findAccountIndex(m_activeUsername);
    if (idx < 0) {
        setError(QStringLiteral("No active account."));
        return false;
    }
    if (!verifyAccountPassword(m_accounts.at(idx), currentPassword)) {
        setError(QStringLiteral("Current password is incorrect."));
        return false;
    }
    if (newPassword.length() < kMinPasswordLen) {
        setError(QStringLiteral("New password must be at least 8 characters."));
        return false;
    }
    if (newPassword != confirmPassword) {
        setError(QStringLiteral("New passwords do not match."));
        return false;
    }

    QByteArray salt(kSaltBytes, 0);
    if (RAND_bytes(reinterpret_cast<unsigned char *>(salt.data()), salt.size()) != 1) {
        setError(QStringLiteral("CSPRNG failure generating salt."));
        return false;
    }
    QByteArray hash;
    if (!deriveHash(newPassword, salt, kPbkdf2Iterations, hash)) {
        setError(QStringLiteral("Failed to derive password key."));
        return false;
    }

    const QByteArray oldSalt = m_accounts[idx].salt;
    const QByteArray oldHash = m_accounts[idx].hash;
    m_accounts[idx].salt = salt;
    m_accounts[idx].hash = hash;
    m_accounts[idx].iterations = kPbkdf2Iterations;
    if (!saveAccounts()) {
        m_accounts[idx].salt = oldSalt;
        m_accounts[idx].hash = oldHash;
        setError(QStringLiteral("Could not save updated password."));
        return false;
    }
    return true;
}

bool AccountService::login(const QString &username, const QString &password)
{
    clearError();
    const QString user = normalizeUsername(username);
    setSelectedLoginUsername(user);
    const int idx = findAccountIndex(user);
    if (idx < 0) {
        setError(QStringLiteral("Invalid username or password."));
        return false;
    }
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (m_accounts[idx].lockedUntilMs > now) {
        updateLockoutTimer();
        setError(QStringLiteral("Too many attempts. Try again in %1s.").arg(remainingLockoutFor(user)));
        return false;
    }

    if (!verifyAccountPassword(m_accounts.at(idx), password)) {
        m_accounts[idx].failedAttempts += 1;
        if (m_accounts[idx].failedAttempts >= kMaxFreeAttempts) {
            const int exponent = qMin(m_accounts[idx].failedAttempts - kMaxFreeAttempts, 5);
            const qint64 delayMs = kBaseLockoutMs * (qint64(1) << exponent);
            m_accounts[idx].lockedUntilMs = now + delayMs;
            updateLockoutTimer();
            setError(QStringLiteral("Too many attempts. Locked for %1s.").arg(delayMs / 1000));
        } else {
            setError(QStringLiteral("Invalid username or password."));
        }
        saveAccounts();
        return false;
    }

    m_accounts[idx].failedAttempts = 0;
    m_accounts[idx].lockedUntilMs = 0;
    saveAccounts();

    m_activeUsername = user;
    m_locked = false;
    emit activeUserChanged();
    emit lockStateChanged();
    return true;
}

void AccountService::lockSession()
{
    if (!m_locked) {
        m_locked = true;
        clearError();
        emit lockStateChanged();
    }
}
