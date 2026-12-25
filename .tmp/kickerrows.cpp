#include <QCoreApplication>
#include <QGuiApplication>
#include <QQmlEngine>
#include <QQmlComponent>
#include <QAbstractItemModel>
#include <QVariant>
#include <cstdio>
int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    QQmlEngine engine;
    QQmlComponent comp(&engine);
    comp.setData("import QtQml\nimport QtQuick\nimport org.kde.plasma.private.kicker 0.0 as Kicker\nKicker.RootModel {}", QUrl());
    if (comp.isError()) { for (auto e: comp.errors()) printf("ERR %s\n", qPrintable(e.toString())); return 1; }
    QObject *rm = comp.create();
    if (!rm) { for (auto e: comp.errors()) printf("ERR2 %s\n", qPrintable(e.toString())); return 1; }
    QMetaObject::invokeMethod(rm, "refresh", Qt::DirectConnection);
    QVariant rc;
    QMetaObject::invokeMethod(rm, "rowCount", Qt::DirectConnection, Q_RETURN_ARG(QVariant, rc));
    printf("rowCount=%d\n", rc.toInt()); fflush(stdout);
    for (int i = 0; i < rc.toInt(); ++i) {
        QVariant label; QMetaObject::invokeMethod(rm, "labelForRow", Qt::DirectConnection, Q_ARG(int, i), Q_RETURN_ARG(QVariant, label));
        QVariant modelVar; QMetaObject::invokeMethod(rm, "modelForRow", Qt::DirectConnection, Q_ARG(int, i), Q_RETURN_ARG(QVariant, modelVar));
        QObject *mobj = modelVar.value<QObject*>();
        int count = -1;
        if (QAbstractItemModel *m = qobject_cast<QAbstractItemModel*>(mobj)) count = m->rowCount();
        QVariant dataVar;
        printf("%d: %s | count=%d | model=%s\n", i, qPrintable(label.toString()), count, mobj ? mobj->metaObject()->className() : "null");
    }
    fflush(stdout);
    return 0;
}
