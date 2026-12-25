#include <QCoreApplication>
#include <QStringList>
#include <QHash>
#include <QSet>
#include <cstdio>
#include <functional>
#include <KServiceGroup>
#include <KService>
static void collect(const KServiceGroup::Ptr &g, QStringList &ids, QSet<QString> &seen) {
    if (!g || !g->isValid()) return;
    auto list = g->entries(true, true, true, false);
    for (const auto &p : list) {
        if (p->isType(KST_KService)) {
            KService::Ptr s(static_cast<KService*>(p.data()));
            if (s->noDisplay() || s->exec().isEmpty()) continue;
            QString id = s->desktopEntryName();
            if (!id.endsWith(QStringLiteral(".desktop"))) id += QStringLiteral(".desktop");
            if (!seen.contains(id)) { seen.insert(id); ids.append(id); }
        } else if (p->isType(KST_KServiceGroup)) {
            KServiceGroup::Ptr sub(static_cast<KServiceGroup*>(p.data()));
            if (sub->childCount() > 0) collect(sub, ids, seen);
        }
    }
}
int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    auto root = KServiceGroup::root();
    auto list = root->entries(true, true, true, false);
    QHash<QString, QStringList> memberships;
    int order = 0;
    for (const auto &p : list) {
        if (!p->isType(KST_KServiceGroup)) continue;
        KServiceGroup::Ptr g(static_cast<KServiceGroup*>(p.data()));
        if (g->noDisplay() || g->childCount() <= 0) continue;
        QStringList ids; QSet<QString> seen;
        collect(g, ids, seen);
        printf("%2d %-12s %-16s %3d\n", order++, qPrintable(g->name()), qPrintable(g->caption()), ids.size());
        for (const QString &id : ids) memberships[id].append(g->name());
    }
    printf("duplicates:\n");
    for (auto it = memberships.begin(); it != memberships.end(); ++it) {
        if (it.value().size() > 1) printf("  %s -> %s\n", qPrintable(it.key()), qPrintable(it.value().join(", ")));
    }
    return 0;
}
