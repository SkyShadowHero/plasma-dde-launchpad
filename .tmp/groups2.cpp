#include <QCoreApplication>
#include <cstdio>
#include <KServiceGroup>
#include <KService>
int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    auto root = KServiceGroup::root();
    auto list = root->entries(true, true, true, false);
    for (const auto &p : list) {
        if (!p->isType(KST_KServiceGroup)) continue;
        KServiceGroup::Ptr g(static_cast<KServiceGroup*>(p.data()));
        QByteArray name = g->name().toUtf8();
        QByteArray cap = g->caption().toUtf8();
        int ch = g->childCount();
        int svc = g->serviceEntries().size();
        int grp = g->groupEntries().size();
        printf("%-14s cap=%-16s child=%3d svc=%3d groups=%2d noDisplay=%d\n", name.constData(), cap.constData(), ch, svc, grp, g->noDisplay());
    }
}
