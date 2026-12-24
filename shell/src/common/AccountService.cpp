// LunaOS Linux Account & Session Lock Service
// SPDX-License-Identifier: GPL-3.0-only

#include "AccountService.h"

#include <QDateTime>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QStringList>

#include <openssl/crypto.h>
#include <security/pam_appl.h>

#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <grp.h>
#include <pwd.h>
#include <unistd.h>

namespace {
constexpr int kMinPasswordLen = 8;
constexpr int kMaxFreeAttempts = 5;
constexpr qint64 kBaseLockoutMs = 30000;
const QString kPrimaryUserFile = QStringLiteral("/var/lib/lunaos/primary-user");
const QString kAccountHelper = QStringLiteral("/usr/local/libexec/lunaos-account-helper");

QString normalizeUsername(const QString &raw)
{
    return raw.trimmed().toLower();
}

bool isValidUsername(const QString &username)
{
    static const QRegularExpression re(QStringLiteral("^[a-z][a-z0-9._-]{1,31}$"));
    return re.match(username).hasMatch();
}

struct PamCredentials {
    const char *password = nullptr;
};

int pamConversation(int count,
                    const struct pam_message **messages,
                    struct pam_response **responses,
                    void *data)
{
    if (count <= 0 || !messages || !responses || !data) {
        return PAM_CONV_ERR;
    }
    const auto *credentials = static_cast<const PamCredentials *>(data);
    auto *reply = static_cast<struct pam_response *>(
        std::calloc(static_cast<size_t>(count), sizeof(struct pam_response)));
    if (!reply) {
        return PAM_BUF_ERR;
    }

    for (int i = 0; i < count; ++i) {
        switch (messages[i]->msg_style) {
        case PAM_PROMPT_ECHO_OFF:
        case PAM_PROMPT_ECHO_ON:
            reply[i].resp = ::strdup(credentials->password ? credentials->password : "");
            if (!reply[i].resp) {
                for (int j = 0; j < i; ++j) {
                    std::free(reply[j].resp);
                }
                std::free(reply);
                return PAM_BUF_ERR;
            }
            reply[i].resp_retcode = 0;
            break;
        case PAM_TEXT_INFO:
        case PAM_ERROR_MSG:
            reply[i].resp = nullptr;
            reply[i].resp_retcode = 0;
            break;
        default:
            for (int j = 0; j < i; ++j) {
                std::free(reply[j].resp);
            }
            std::free(reply);
            return PAM_CONV_ERR;
        }
    }

    *responses = reply;
    return PAM_SUCCESS;
}
} // namespace

AccountService::AccountService(QObject *parent)
    : QObject(parent)
{
    if (const struct passwd *current = ::getpwuid(::getuid())) {
        m_activeUsername = QString::fromLocal8Bit(current->pw_name);
    }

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

bool AccountService::needsSetup() const
{
    const QString primary = primaryUsername();
    if (!isValidUsername(primary)) {
        return true;
    }
    const QByteArray name = primary.toLocal8Bit();
    return ::getpwnam(name.constData()) == nullptr;
}

QString AccountService::primaryUsername() const
{
    QFile file(kPrimaryUserFile);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QString::fromUtf8(file.readAll()).trimmed();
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
    const int index = findAccountIndex(m_activeUsername);
    return index >= 0 ? m_accounts.at(index).displayName : m_activeUsername;
}

bool AccountService::activeIsAdmin() const
{
    return isAdminUser(m_activeUsername);
}

QVariantList AccountService::accounts() const
{
    QVariantList result;
    result.reserve(m_accounts.size());
    for (const LocalAccount &account : m_accounts) {
        result.push_back(QVariantMap{
            { QStringLiteral("username"), account.username },
            { QStringLiteral("displayName"), account.displayName },
            { QStringLiteral("isAdmin"), account.isAdmin },
            { QStringLiteral("initials"), account.displayName.isEmpty()
                ? account.username.left(2).toUpper()
                : account.displayName.left(1).toUpper() },
        });
    }
    return result;
}

int AccountService::findAccountIndex(const QString &username) const
{
    const QString normalized = normalizeUsername(username);
    for (int i = 0; i < m_accounts.size(); ++i) {
        if (m_accounts.at(i).username == normalized) {
            return i;
        }
    }
    return -1;
}

bool AccountService::isAdminUser(const QString &username) const
{
    if (username.isEmpty()) {
        return false;
    }

    QFile groupFile(QStringLiteral("/etc/group"));
    if (!groupFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return false;
    }

    while (!groupFile.atEnd()) {
        const QStringList fields = QString::fromUtf8(groupFile.readLine()).trimmed().split(u':');
        if (fields.size() < 4 || (fields.at(0) != QStringLiteral("sudo")
                                  && fields.at(0) != QStringLiteral("lunaos-admin"))) {
            continue;
        }
        const QStringList members = fields.at(3).split(u',', Qt::SkipEmptyParts);
        if (members.contains(username)) {
            return true;
        }
        const QByteArray userBytes = username.toLocal8Bit();
        const struct passwd *user = ::getpwnam(userBytes.constData());
        bool gidOk = false;
        const uint groupId = fields.at(2).toUInt(&gidOk);
        if (user && gidOk && user->pw_gid == static_cast<gid_t>(groupId)) {
            return true;
        }
    }
    return false;
}

void AccountService::loadAccounts()
{
    m_accounts.clear();

    const QString primary = primaryUsername();
    QFile passwdFile(QStringLiteral("/etc/passwd"));
    if (passwdFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!passwdFile.atEnd()) {
            const QStringList fields = QString::fromUtf8(passwdFile.readLine()).trimmed().split(u':');
            if (fields.size() < 7) {
                continue;
            }

            bool uidOk = false;
            const uint uid = fields.at(2).toUInt(&uidOk);
            if (!uidOk || uid < 1000 || uid >= 60000) {
                continue;
            }
            const QString shell = fields.at(6);
            if (shell.endsWith(QStringLiteral("/nologin")) || shell.endsWith(QStringLiteral("/false"))) {
                continue;
            }

            const QString username = normalizeUsername(fields.at(0));
            if (!isValidUsername(username) || (!primary.isEmpty() && username == QStringLiteral("luna"))) {
                continue;
            }
            QString displayName = fields.at(4).section(u',', 0, 0).trimmed();
            if (displayName.isEmpty()) {
                displayName = username;
            }
            m_accounts.push_back(LocalAccount{username, displayName, isAdminUser(username), uid});
        }
    }

    std::sort(m_accounts.begin(), m_accounts.end(), [](const LocalAccount &a, const LocalAccount &b) {
        return a.username < b.username;
    });

    if (const struct passwd *current = ::getpwuid(::getuid())) {
        m_activeUsername = QString::fromLocal8Bit(current->pw_name);
    }
    emit accountsChanged();
    emit activeUserChanged();
}

bool AccountService::runAccountHelper(const QJsonObject &request, QString *errorMessage) const
{
    QProcess process;
    process.setProgram(QStringLiteral("/usr/bin/sudo"));
    process.setArguments({ QStringLiteral("-n"), kAccountHelper });
    process.setProcessChannelMode(QProcess::SeparateChannels);
    process.start();

    if (!process.waitForStarted(3000)) {
        if (errorMessage) *errorMessage = QStringLiteral("Could not start the Linux account helper.");
        return false;
    }

    QByteArray payload = QJsonDocument(request).toJson(QJsonDocument::Compact);
    qint64 offset = 0;
    while (offset < payload.size()) {
        const qint64 written = process.write(payload.constData() + offset, payload.size() - offset);
        if (written <= 0) {
            OPENSSL_cleanse(payload.data(), static_cast<size_t>(payload.size()));
            process.kill();
            process.waitForFinished(1000);
            if (errorMessage) *errorMessage = QStringLiteral("Could not send the Linux account request.");
            return false;
        }
        offset += written;
    }
    OPENSSL_cleanse(payload.data(), static_cast<size_t>(payload.size()));
    process.closeWriteChannel();

    if (!process.waitForFinished(15000)) {
        process.kill();
        process.waitForFinished(1000);
        if (errorMessage) *errorMessage = QStringLiteral("Linux account helper timed out.");
        return false;
    }

    const QByteArray standardOutput = process.readAllStandardOutput();
    const QByteArray standardError = process.readAllStandardError().trimmed();
    const QJsonDocument response = QJsonDocument::fromJson(standardOutput);
    const QString helperError = response.isObject()
        ? response.object().value(QStringLiteral("error")).toString()
        : QString();

    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0
        || !response.isObject() || !response.object().value(QStringLiteral("ok")).toBool()) {
        if (errorMessage) {
            *errorMessage = !helperError.isEmpty() ? helperError
                : (!standardError.isEmpty() ? QString::fromLocal8Bit(standardError)
                                            : QStringLiteral("Linux account operation failed."));
        }
        return false;
    }
    return true;
}

bool AccountService::authenticatePam(const QString &username, const QString &password) const
{
    if (username.isEmpty() || password.isEmpty()) {
        return false;
    }

    QByteArray userBytes = username.toLocal8Bit();
    QByteArray passwordBytes = password.toUtf8();
    PamCredentials credentials{passwordBytes.constData()};
    struct pam_conv conversation {
        pamConversation,
        &credentials
    };
    pam_handle_t *handle = nullptr;
    int result = ::pam_start("lunaos", userBytes.constData(), &conversation, &handle);
    if (result == PAM_SUCCESS) {
        result = ::pam_authenticate(handle, 0);
    }
    if (result == PAM_SUCCESS) {
        result = ::pam_acct_mgmt(handle, 0);
    }
    if (handle) {
        (void)::pam_end(handle, result);
    }
    OPENSSL_cleanse(passwordBytes.data(), static_cast<size_t>(passwordBytes.size()));
    return result == PAM_SUCCESS;
}

int AccountService::remainingLockoutFor(const QString &username) const
{
    const auto it = m_loginLockouts.constFind(normalizeUsername(username));
    if (it == m_loginLockouts.constEnd()) {
        return 0;
    }
    const qint64 remaining = it->lockedUntilMs - QDateTime::currentMSecsSinceEpoch();
    return remaining > 0 ? static_cast<int>((remaining + 999) / 1000) : 0;
}

int AccountService::lockoutSecondsRemaining() const
{
    return remainingLockoutFor(m_selectedLoginUsername);
}

void AccountService::updateLockoutTimer()
{
    if (lockoutSecondsRemaining() > 0 && !m_lockoutTimer.isActive()) {
        m_lockoutTimer.start();
    }
}

void AccountService::setError(const QString &message)
{
    if (m_lastError != message) {
        m_lastError = message;
        emit errorChanged();
    }
}

void AccountService::clearError()
{
    setError(QString());
}

int AccountService::passwordStrength(const QString &password) const
{
    if (password.isEmpty()) return 0;
    int score = 0;
    if (password.length() >= 8) ++score;
    if (password.length() >= 12) ++score;

    bool upper = false, lower = false, digit = false, symbol = false;
    for (QChar character : password) {
        if (character.isUpper()) upper = true;
        else if (character.isLower()) lower = true;
        else if (character.isDigit()) digit = true;
        else symbol = true;
    }
    const int classes = (upper ? 1 : 0) + (lower ? 1 : 0) + (digit ? 1 : 0) + (symbol ? 1 : 0);
    if (classes >= 2) ++score;
    if (classes >= 3 && password.length() >= 10) ++score;
    return qBound(0, score, 4);
}

bool AccountService::createInitialAccount(const QString &displayName,
                                          const QString &username,
                                          const QString &password,
                                          const QString &confirmPassword)
{
    clearError();
    const QString display = displayName.trimmed();
    const QString user = normalizeUsername(username);
    if (!needsSetup()) {
        setError(QStringLiteral("The primary Linux account has already been created."));
        return false;
    }
    if (user == QStringLiteral("luna")) {
        setError(QStringLiteral("'luna' is reserved for the temporary live-session account."));
        return false;
    }
    if (display.isEmpty()) {
        setError(QStringLiteral("Display name is required."));
        return false;
    }
    if (!isValidUsername(user)) {
        setError(QStringLiteral("Username must start with a letter and contain 2–32 lowercase letters, numbers, '.', '_' or '-'."));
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

    QString helperError;
    const QJsonObject request{
        { QStringLiteral("action"), QStringLiteral("bootstrap") },
        { QStringLiteral("username"), user },
        { QStringLiteral("display_name"), display },
        { QStringLiteral("password"), password },
    };
    if (!runAccountHelper(request, &helperError)) {
        setError(helperError);
        return false;
    }

    m_locked = true;
    setError(QStringLiteral("Linux account created. Switching to /home/%1…").arg(user));
    loadAccounts();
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
    const QString user = normalizeUsername(username);
    const QString display = displayName.trimmed();
    if (!activeIsAdmin() || !authenticatePam(m_activeUsername, adminPassword)) {
        setError(QStringLiteral("Administrator authentication failed."));
        return false;
    }
    if (display.isEmpty() || !isValidUsername(user) || password.length() < kMinPasswordLen) {
        setError(QStringLiteral("Enter a valid name, username and password of at least 8 characters."));
        return false;
    }
    if (findAccountIndex(user) >= 0) {
        setError(QStringLiteral("That Linux username already exists."));
        return false;
    }

    QString helperError;
    if (!runAccountHelper(QJsonObject{
            { QStringLiteral("action"), QStringLiteral("add") },
            { QStringLiteral("username"), user },
            { QStringLiteral("display_name"), display },
            { QStringLiteral("password"), password },
            { QStringLiteral("admin"), makeAdmin },
        }, &helperError)) {
        setError(helperError);
        return false;
    }
    loadAccounts();
    return true;
}

bool AccountService::deleteAccount(const QString &adminPassword, const QString &username)
{
    clearError();
    const QString user = normalizeUsername(username);
    if (!activeIsAdmin() || !authenticatePam(m_activeUsername, adminPassword)) {
        setError(QStringLiteral("Administrator authentication failed."));
        return false;
    }
    if (user == m_activeUsername || user == primaryUsername()) {
        setError(QStringLiteral("The active or primary Linux account cannot be deleted."));
        return false;
    }
    if (findAccountIndex(user) < 0) {
        setError(QStringLiteral("Linux account not found."));
        return false;
    }

    QString helperError;
    if (!runAccountHelper(QJsonObject{
            { QStringLiteral("action"), QStringLiteral("delete") },
            { QStringLiteral("username"), user },
        }, &helperError)) {
        setError(helperError);
        return false;
    }
    loadAccounts();
    return true;
}

bool AccountService::changePassword(const QString &currentPassword,
                                    const QString &newPassword,
                                    const QString &confirmPassword)
{
    clearError();
    if (!authenticatePam(m_activeUsername, currentPassword)) {
        setError(QStringLiteral("Current Linux password is incorrect."));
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

    QString helperError;
    if (!runAccountHelper(QJsonObject{
            { QStringLiteral("action"), QStringLiteral("password") },
            { QStringLiteral("username"), m_activeUsername },
            { QStringLiteral("password"), newPassword },
        }, &helperError)) {
        setError(helperError);
        return false;
    }
    return true;
}

bool AccountService::login(const QString &username, const QString &password)
{
    clearError();
    const QString user = normalizeUsername(username);
    setSelectedLoginUsername(user);
    if (!isValidUsername(user) || findAccountIndex(user) < 0) {
        setError(QStringLiteral("Select a valid Linux account."));
        return false;
    }
    if (remainingLockoutFor(user) > 0) {
        updateLockoutTimer();
        setError(QStringLiteral("Too many attempts. Try again in %1s.").arg(remainingLockoutFor(user)));
        return false;
    }
    LoginLockout &lockout = m_loginLockouts[user];
    if (!authenticatePam(user, password)) {
        ++lockout.failedAttempts;
        if (lockout.failedAttempts >= kMaxFreeAttempts) {
            const int exponent = qMin(lockout.failedAttempts - kMaxFreeAttempts, 5);
            const qint64 delay = kBaseLockoutMs * (qint64(1) << exponent);
            lockout.lockedUntilMs = QDateTime::currentMSecsSinceEpoch() + delay;
            updateLockoutTimer();
            setError(QStringLiteral("Too many attempts. Locked for %1s.").arg(delay / 1000));
        } else {
            setError(QStringLiteral("Linux authentication failed."));
        }
        return false;
    }

    lockout.failedAttempts = 0;
    lockout.lockedUntilMs = 0;
    if (user != m_activeUsername) {
        const bool firstSessionSwitch = m_activeUsername == QStringLiteral("luna")
            && user == primaryUsername();
        if (!activeIsAdmin() && !firstSessionSwitch) {
            setError(QStringLiteral("Ask an administrator to switch Linux users."));
            return false;
        }
        QString helperError;
        if (!runAccountHelper(QJsonObject{
                { QStringLiteral("action"), QStringLiteral("switch") },
                { QStringLiteral("username"), user },
            }, &helperError)) {
            setError(helperError);
            return false;
        }
        setError(QStringLiteral("Password accepted. Switching to the %1 Linux session…").arg(user));
        return false;
    }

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
