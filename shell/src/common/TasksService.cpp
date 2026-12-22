// LunaOS Persisted Local Task List Service
// SPDX-License-Identifier: GPL-3.0-only

#include "TasksService.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QVariantMap>

TasksService::TasksService(QObject *parent)
    : QObject(parent)
{
    load();
}

QString TasksService::storagePath() const
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    return (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.config") : base)
        + QStringLiteral("/lunaos/tasks.json");
}

void TasksService::load()
{
    m_tasks.clear();
    QFile f(storagePath());
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) return;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isArray()) return;
    for (const QJsonValue &v : doc.array()) {
        if (!v.isObject()) continue;
        const QJsonObject o = v.toObject();
        const QString title = o.value(QStringLiteral("title")).toString().trimmed();
        if (title.isEmpty()) continue;
        m_tasks.push_back(QVariantMap{
            { "title", title },
            { "done", o.value(QStringLiteral("done")).toBool(false) },
        });
    }
}

void TasksService::save() const
{
    const QString path = storagePath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    QJsonArray arr;
    for (const QVariant &item : m_tasks) {
        const QVariantMap m = item.toMap();
        arr.append(QJsonObject{
            { "title", m.value(QStringLiteral("title")).toString() },
            { "done", m.value(QStringLiteral("done")).toBool() },
        });
    }
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
        f.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
    }
}

void TasksService::addTask(const QString &title)
{
    const QString t = title.trimmed();
    if (t.isEmpty() || m_tasks.size() >= 64) return;
    m_tasks.push_back(QVariantMap{ { "title", t }, { "done", false } });
    save();
    emit tasksChanged();
}

void TasksService::toggleTask(int index)
{
    if (index < 0 || index >= m_tasks.size()) return;
    QVariantMap m = m_tasks[index].toMap();
    m[QStringLiteral("done")] = !m.value(QStringLiteral("done")).toBool();
    m_tasks[index] = m;
    save();
    emit tasksChanged();
}

void TasksService::removeTask(int index)
{
    if (index < 0 || index >= m_tasks.size()) return;
    m_tasks.removeAt(index);
    save();
    emit tasksChanged();
}
