// LunaOS Persisted Local Task List Service (~/.config/lunaos/tasks.json)
// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

class TasksService final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList tasks READ tasks NOTIFY tasksChanged)

public:
    explicit TasksService(QObject *parent = nullptr);

    QVariantList tasks() const { return m_tasks; }

    Q_INVOKABLE void addTask(const QString &title);
    Q_INVOKABLE void toggleTask(int index);
    Q_INVOKABLE void removeTask(int index);

signals:
    void tasksChanged();

private:
    QString storagePath() const;
    void load();
    void save() const;

    QVariantList m_tasks;
};
