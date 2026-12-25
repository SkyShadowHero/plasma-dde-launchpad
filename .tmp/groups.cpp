#include <QCoreApplication>
#include <QString>
#include <cstdio>
#include <KServiceGroup>
#include <KService>
int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    auto root = KServiceGroup::root();
    if (!root) return 1;
    auto list = root->entries(true, true, true, false);
    for (const auto &p : list) {
        if (p->isType(KST_KServiceGroup)) {
            KServiceGroup::Ptr g(static_cast<KServiceGroup*>(p.data()));
            printf("%-28s caption=%-20s noDisplay=%d childCount=%d services=%d\n", qPrintable(g->name()), qPrintable(g->caption()), g->noDisplay(), g->childCount(), g->serviceEntries().size());
        } else if (p->isType(KST_KService)) {
            KService::Ptr s(static_cast<KService*>(p.data()));
            printf("SERVICE %s\n", qPrintable(s->desktopEntryName()));
        } else {
            printf("OTHER type=%d\n", (int)p->sycocaType());
        }
    }
    return 0;
}
