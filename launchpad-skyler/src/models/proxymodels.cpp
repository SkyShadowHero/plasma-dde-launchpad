// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "proxymodels.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QCollator>
#include <QDateTime>
#include <QRegularExpression>

#include <algorithm>

static const char *kPreferencesConfig = "launchpad-preferencesrc";

// Forward model layout/row changes as a QML-friendly `count` notification.
template <typename Model>
static void bindCountNotify(Model *model)
{
    const auto emitCount = [model]() { Q_EMIT model->countChanged(); };
    QObject::connect(model, &QAbstractItemModel::rowsInserted, model, emitCount);
    QObject::connect(model, &QAbstractItemModel::rowsRemoved, model, emitCount);
    QObject::connect(model, &QAbstractItemModel::modelReset, model, emitCount);
    QObject::connect(model, &QAbstractItemModel::layoutChanged, model, emitCount);
}

// ───────────────────────── UsagePreferences ─────────────────────────

UsagePreferences &UsagePreferences::instance()
{
    static UsagePreferences self;
    return self;
}

UsagePreferences::UsagePreferences()
{
    const auto group = KSharedConfig::openConfig(kPreferencesConfig)->group(QStringLiteral("Preferences"));
    m_pinned = group.readEntry(QStringLiteral("pinned"), QStringList());
    m_dontRecommend = group.readEntry(QStringLiteral("dontRecommend"), QStringList());
    m_removedRecent = group.readEntry(QStringLiteral("removedRecent"), QStringList());
    m_autoRecommend = group.readEntry(QStringLiteral("autoRecommend"), true);
    connect(&ItemArrangementProxyModel::instance(), &QAbstractItemModel::modelReset,
            this, &UsagePreferences::changed);
}

void UsagePreferences::save()
{
    auto group = KSharedConfig::openConfig(kPreferencesConfig)->group(QStringLiteral("Preferences"));
    group.writeEntry(QStringLiteral("pinned"), m_pinned);
    group.writeEntry(QStringLiteral("dontRecommend"), m_dontRecommend);
    group.writeEntry(QStringLiteral("removedRecent"), m_removedRecent);
    group.writeEntry(QStringLiteral("autoRecommend"), m_autoRecommend);
    KSharedConfig::openConfig(kPreferencesConfig)->sync();
    Q_EMIT changed();
}

void UsagePreferences::setAutoRecommend(bool enabled)
{
    if (m_autoRecommend == enabled)
        return;
    m_autoRecommend = enabled;
    save();
}

void UsagePreferences::setPinned(const QString &id, bool pinned)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(id);
    if (pinned && !m_pinned.contains(normalized))
        m_pinned.append(normalized);
    else if (!pinned)
        m_pinned.removeAll(normalized);
    else
        return;
    save();
}

void UsagePreferences::movePin(const QString &id, const QString &target, bool before)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(id);
    const QString targetNormalized = AppsModel::instance().normalizedDesktopId(target);
    m_pinned.removeAll(normalized);
    int idx = m_pinned.indexOf(targetNormalized);
    if (idx < 0)
        idx = m_pinned.size();
    m_pinned.insert(before ? idx : idx + 1, normalized);
    save();
}

void UsagePreferences::dontRecommend(const QString &id)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(id);
    if (!m_dontRecommend.contains(normalized)) {
        m_dontRecommend.append(normalized);
        save();
    }
}

void UsagePreferences::removeRecent(const QString &id)
{
    const QString normalized = AppsModel::instance().normalizedDesktopId(id);
    if (!m_removedRecent.contains(normalized)) {
        m_removedRecent.append(normalized);
        save();
    }
}

bool UsagePreferences::canRecommend(const QString &id) const
{
    return m_autoRecommend && !m_dontRecommend.contains(AppsModel::instance().normalizedDesktopId(id));
}

bool UsagePreferences::showInRecent(const QString &id) const
{
    return !m_removedRecent.contains(AppsModel::instance().normalizedDesktopId(id));
}

// ─────────────────── CategorizedSortProxyModel ───────────────────

CategorizedSortProxyModel &CategorizedSortProxyModel::instance()
{
    static CategorizedSortProxyModel self;
    return self;
}

CategorizedSortProxyModel::CategorizedSortProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    const int saved = KSharedConfig::openConfig()->group(QStringLiteral("General"))
                          .readEntry(QStringLiteral("categoryType"), static_cast<int>(Alphabetary));
    m_categoryType = static_cast<CategoryType>(qBound(0, saved, 2));
    m_sectionRoleName = m_categoryType == Alphabetary ? QStringLiteral("sectionLetter")
                                                     : QStringLiteral("category");
    setSourceModel(&AppsModel::instance());
    setDynamicSortFilter(true);
    sort(0, Qt::AscendingOrder);
    // The app model is populated asynchronously (desktop-file scan). Force a
    // full re-sort after each reset so category rows always stay grouped
    // under a single section header instead of being interleaved.
    connect(&AppsModel::instance(), &QAbstractItemModel::modelReset, this, [this]() {
        invalidate();
        sort(0, Qt::AscendingOrder);
    }, Qt::QueuedConnection);
    connect(&UsagePreferences::instance(), &UsagePreferences::changed,
            this, [this]() { invalidateFilter(); });
}

void CategorizedSortProxyModel::setCategoryType(CategoryType categoryType)
{
    if (m_categoryType == categoryType)
        return;
    m_categoryType = categoryType;
    m_sectionRoleName = m_categoryType == Alphabetary ? QStringLiteral("sectionLetter")
                                                     : QStringLiteral("category");
    Q_EMIT sectionRoleNameChanged();
    KSharedConfig::openConfig()->group(QStringLiteral("General"))
        .writeEntry(QStringLiteral("categoryType"), static_cast<int>(categoryType));
    Q_EMIT categoryTypeChanged();
    invalidate();
    sort(0, Qt::AscendingOrder);
}

CategorizedSortProxyModel::CategoryType CategorizedSortProxyModel::categoryType() const
{
    return m_categoryType;
}

QString CategorizedSortProxyModel::sortRoleName() const
{
    switch (m_categoryType) {
    case Alphabetary:
        return QStringLiteral("transliterated");
    case DDECategory:
        return QStringLiteral("category");
    case FreeCategory:
        return QStringLiteral("pinned");
    }
    return QString();
}

QList<QString> CategorizedSortProxyModel::alphabetarySections() const
{
    QList<QString> sections;
    for (char c = 'A'; c <= 'Z'; ++c)
        sections.append(QString(QChar(c)));
    sections.append(QStringLiteral("#"));
    return sections;
}

QList<int> CategorizedSortProxyModel::DDECategorySections() const
{
    QList<int> sections;
    for (int i = 0; i < AppsModel::instance().categoryCount(); ++i)
        sections.append(i);
    return sections;
}

int CategorizedSortProxyModel::categoryForRow(int row) const
{
    if (row < 0 || row >= rowCount())
        return -1;
    return data(index(row, 0), AppsModel::DDECategoryRole).toInt();
}

QVariant CategorizedSortProxyModel::data(const QModelIndex &index, int role) const
{
    if (role == SectionLetterRole) {
        const QString s = QSortFilterProxyModel::data(index, AppsModel::TransliteratedRole).toString();
        for (const QChar ch : s) {
            if (ch.isSpace() || ch.category() == QChar::Other_Format)
                continue;
            const QChar upper = ch.toUpper();
            if (upper >= QLatin1Char('A') && upper <= QLatin1Char('Z'))
                return QString(upper);
            return QStringLiteral("#");
        }
        return QStringLiteral("#");
    }
    return QSortFilterProxyModel::data(index, role);
}

QString CategorizedSortProxyModel::sectionLetterForRow(int row) const
{
    if (row < 0 || row >= rowCount())
        return QString();
    return data(index(row, 0), SectionLetterRole).toString();
}

QHash<int, QByteArray> CategorizedSortProxyModel::roleNames() const
{
    QHash<int, QByteArray> roles = QSortFilterProxyModel::roleNames();
    roles.insert(SectionLetterRole, QByteArrayLiteral("sectionLetter"));
    return roles;
}

bool CategorizedSortProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const auto *src = sourceModel();
    if (!src)
        return QSortFilterProxyModel::lessThan(left, right);

    // Pinning only affects the Frequently Used panel. All Apps keeps its
    // normal alphabetical / category order so pinned apps are not pulled out
    // of their section to the top of the list.
    if (m_categoryType == DDECategory) {
        const int lc = src->data(left, AppsModel::DDECategoryRole).toInt();
        const int rc = src->data(right, AppsModel::DDECategoryRole).toInt();
        if (lc != rc)
            return lc < rc;
    }
    QCollator collator;
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    collator.setNumericMode(true);
    const QString ln = src->data(left, AppsModel::TransliteratedRole).toString();
    const QString rn = src->data(right, AppsModel::TransliteratedRole).toString();
    return collator.compare(ln, rn) < 0;
}

// ─────────────────── CategoryAppsProxyModel ───────────────────

CategoryAppsProxyModel &CategoryAppsProxyModel::instance()
{
    static CategoryAppsProxyModel self;
    return self;
}

CategoryAppsProxyModel::CategoryAppsProxyModel(QObject *parent)
    : QAbstractListModel(parent)
{
    connect(&AppsModel::instance(), &QAbstractItemModel::modelReset,
            this, &CategoryAppsProxyModel::rebuild);
    rebuild();
}

int CategoryAppsProxyModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid())
        return 0;
    return m_rows.size();
}

QVariant CategoryAppsProxyModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_rows.size())
        return {};
    const Row &r = m_rows.at(index.row());
    if (role == AppsModel::DDECategoryRole)
        return r.category;
    return AppsModel::instance().data(AppsModel::instance().index(r.sourceRow, 0), role);
}

QHash<int, QByteArray> CategoryAppsProxyModel::roleNames() const
{
    return AppsModel::instance().roleNames();
}

int CategoryAppsProxyModel::categoryForRow(int row) const
{
    if (row < 0 || row >= m_rows.size())
        return -1;
    return m_rows.at(row).category;
}

int CategoryAppsProxyModel::categoryAppCount(int category) const
{
    int count = 0;
    for (const Row &r : m_rows) {
        if (r.category == category)
            ++count;
    }
    return count;
}

QList<int> CategoryAppsProxyModel::DDECategorySections() const
{
    QList<int> sections;
    for (int i = 0; i < AppsModel::instance().categoryCount(); ++i)
        sections.append(i);
    return sections;
}

void CategoryAppsProxyModel::rebuild()
{
    beginResetModel();
    m_rows.clear();

    const auto &apps = AppsModel::instance().entries();
    QCollator collator;
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    collator.setNumericMode(true);

    for (int category = 0; category < AppsModel::instance().categoryCount(); ++category) {
        QVector<int> categoryRows;
        for (int i = 0; i < apps.size(); ++i) {
            if (apps.at(i).plasmaCategories.contains(category))
                categoryRows.append(i);
        }
        std::sort(categoryRows.begin(), categoryRows.end(), [&](int a, int b) {
            const AppsModel::AppEntry &ea = apps.at(a);
            const AppsModel::AppEntry &eb = apps.at(b);
            const int cmp = collator.compare(ea.transliterated, eb.transliterated);
            if (cmp != 0)
                return cmp < 0;
            return collator.compare(ea.name, eb.name) < 0;
        });
        for (int row : categoryRows)
            m_rows.append({row, category});
    }

    endResetModel();
    Q_EMIT countChanged();
}

// ─────────────────── SortProxyModel / FreeSortProxyModel ───────────────────

SortProxyModel::SortProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
}

void SortProxyModel::setSortRole(int role)
{
    if (m_sortRole == role)
        return;
    m_sortRole = role;
    Q_EMIT sortRoleChanged();
    sort(m_sortColumn, Qt::AscendingOrder);
}

void SortProxyModel::setSortColumn(int column)
{
    if (m_sortColumn == column)
        return;
    m_sortColumn = column;
    Q_EMIT sortColumnChanged();
    sort(m_sortColumn, Qt::AscendingOrder);
}

bool SortProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const QVariant lv = sourceModel()->data(left, m_sortRole);
    const QVariant rv = sourceModel()->data(right, m_sortRole);
    if (lv.userType() == QMetaType::QString && rv.userType() == QMetaType::QString)
        return QCollator().compare(lv.toString(), rv.toString()) < 0;
    if (lv.canConvert<qreal>() && rv.canConvert<qreal>())
        return lv.toReal() < rv.toReal();
    return lv.toString() < rv.toString();
}

FreeSortProxyModel::FreeSortProxyModel(QObject *parent)
    : SortProxyModel(parent)
{
}

bool FreeSortProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const auto *src = sourceModel();
    const int lp = src->data(left, ItemArrangementProxyModel::PageRole).toInt();
    const int rp = src->data(right, ItemArrangementProxyModel::PageRole).toInt();
    if (lp != rp)
        return lp < rp;
    const int li = src->data(left, ItemArrangementProxyModel::IndexInPageRole).toInt();
    const int ri = src->data(right, ItemArrangementProxyModel::IndexInPageRole).toInt();
    return li < ri;
}

// ─────────────────── SearchFilterProxyModel ───────────────────

SearchFilterProxyModel &SearchFilterProxyModel::instance()
{
    static SearchFilterProxyModel self;
    return self;
}

SearchFilterProxyModel::SearchFilterProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    setSourceModel(&AppsModel::instance());
    setDynamicSortFilter(false);
    bindCountNotify(this);
}

void SearchFilterProxyModel::setFilterRegularExpression(const QString &pattern)
{
    const QString normalized = pattern.trimmed().toLower();
    if (m_query == normalized)
        return;
    m_query = normalized;
    invalidate();
}

void SearchFilterProxyModel::invalidate()
{
    invalidateFilter();
    sort(0, Qt::AscendingOrder);
}

static QString compactLower(const QString &text)
{
    QString result = text.toLower();
    result.remove(QLatin1Char(' '));
    return result;
}

// First letter of each word of a (transliterated) name: "wei xin" -> "wx",
// "Visual Studio Code" -> "vsc". Matches Dtk::Core::firstLetters closely
// enough for Chinese jianpin and Western acronym searches.
static QString firstLettersOf(const QString &text)
{
    static const QRegularExpression separators(QStringLiteral("[\\s,]+"));
    const QStringList words = text.split(separators, Qt::SkipEmptyParts);
    QString result;
    for (const QString &word : words) {
        if (word.isEmpty())
            continue;
        const QChar first = word.at(0);
        if (first.isLetterOrNumber())
            result += first.toLower();
    }
    return result;
}

int SearchFilterProxyModel::matchRank(const QModelIndex &index) const
{
    if (m_query.isEmpty() || !index.isValid())
        return -1;
    const auto *src = sourceModel();
    if (!src)
        return -1;

    const QString displayName = src->data(index, Qt::DisplayRole).toString();
    const QString name = src->data(index, AppsModel::NameRole).toString();
    const QString vendor = src->data(index, AppsModel::VendorRole).toString();
    const QString genericName = src->data(index, AppsModel::GenericNameRole).toString();
    const QString transliterated = src->data(index, AppsModel::AllTransliteratedRole).toString();
    const QString desktopId = src->data(index, AppsModel::DesktopIdRole).toString();

    const QString targetName = (vendor == QLatin1String("deepin") && !genericName.isEmpty())
        ? genericName : name;

    const QString query = compactLower(m_query);
    const QString displayLower = compactLower(displayName);
    const QString targetLower = compactLower(targetName);
    const QString translitLower = transliterated.toLower();
    const QString translitCompact = compactLower(transliterated);
    const QString jianpin = firstLettersOf(transliterated);
    const QString nameFirstLetters = firstLettersOf(targetName);
    const QString desktopLower = compactLower(desktopId);

    const QRegularExpression englishSearch(QStringLiteral("^[a-zA-Z0-9\\s\\-\\.]+$"));
    const bool isEnglishSearch = englishSearch.match(m_query).hasMatch();
    const QRegularExpression startsWithEnglish(QStringLiteral("^[a-zA-Z][a-zA-Z0-9]*"));

    auto wordStarts = [](const QString &text, const QString &needle) {
        const QStringList words = text.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (const QString &word : words) {
            if (compactLower(word).startsWith(needle))
                return true;
        }
        return false;
    };

    auto capitalizedWords = [&]() {
        static const QRegularExpression capitalized(QStringLiteral("\\b[A-Z][A-Za-z0-9]*"));
        QStringList words;
        auto it = capitalized.globalMatch(targetName);
        while (it.hasNext())
            words << it.next().captured(0).toLower();
        return words.join(QLatin1Char(' '));
    };

    // Mirrors deepin's calculateWeight priority order: the smaller the rank,
    // the better the match.
    enum Rank {
        DisplayExact = 0,
        TargetExact,
        TransliteratedStart,
        JianpinExact,
        JianpinStart,
        DisplayStartChinese,
        DisplayStartEnglish,
        DisplayWordStart,
        NameFirstLettersStart,
        TargetStart,
        TargetWordStart,
        DisplayMiddle,
        TransliteratedWordStart,
        TargetMiddle,
        TransliteratedMiddle,
        NameFirstLettersMiddle,
        JianpinMiddle,
        CapitalizedWordStart,
        CapitalizedWordMiddle,
        DesktopIdMatch,
    };

    if (displayLower == query)
        return DisplayExact;
    if (targetLower == query)
        return TargetExact;
    if (translitCompact.startsWith(query))
        return TransliteratedStart;
    if (jianpin == query)
        return JianpinExact;
    if (jianpin.startsWith(query))
        return JianpinStart;
    if (displayLower.startsWith(query))
        return startsWithEnglish.match(displayName).hasMatch() ? DisplayStartEnglish : DisplayStartChinese;
    if (displayLower.contains(query) && wordStarts(displayName, query))
        return DisplayWordStart;
    if (nameFirstLetters.startsWith(query))
        return NameFirstLettersStart;
    if (targetLower.startsWith(query))
        return TargetStart;
    if (targetLower.contains(query) && wordStarts(targetName, query))
        return TargetWordStart;
    if (displayLower.contains(query))
        return DisplayMiddle;
    if (translitLower.contains(query) && wordStarts(transliterated, query))
        return TransliteratedWordStart;
    if (targetLower.contains(query))
        return TargetMiddle;
    if (translitLower.contains(query) || translitCompact.contains(query))
        return TransliteratedMiddle;
    if (nameFirstLetters.contains(query))
        return NameFirstLettersMiddle;
    if (jianpin.contains(query))
        return JianpinMiddle;
    if (isEnglishSearch && capitalizedWords().startsWith(query))
        return CapitalizedWordStart;
    if (isEnglishSearch && capitalizedWords().contains(query))
        return CapitalizedWordMiddle;

    const bool searchById = KSharedConfig::openConfig()->group(QStringLiteral("General"))
                                .readEntry(QStringLiteral("searchByDesktopId"), true);
    if (searchById && desktopLower.contains(query))
        return DesktopIdMatch;
    return -1;
}

bool SearchFilterProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    const auto *src = sourceModel();
    if (!src)
        return false;
    const QModelIndex idx = src->index(sourceRow, 0, sourceParent);
    return matchRank(idx) >= 0;
}

bool SearchFilterProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const int lw = matchRank(left);
    const int rw = matchRank(right);
    if (lw != rw)
        return lw < rw;
    const auto *src = sourceModel();
    const int ll = src->data(left, AppsModel::LaunchedTimesRole).toInt();
    const int rl = src->data(right, AppsModel::LaunchedTimesRole).toInt();
    if (ll != rl)
        return ll > rl;
    return src->data(left, AppsModel::NameRole).toString().localeAwareCompare(
               src->data(right, AppsModel::NameRole).toString()) < 0;
}

// ─────────────────── FrequentlyUsedProxyModel ───────────────────

FrequentlyUsedProxyModel::FrequentlyUsedProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    setDynamicSortFilter(true);
    connect(&UsagePreferences::instance(), &UsagePreferences::changed, this, [this]() {
        invalidateFilter();
        invalidate();
        sort(0, Qt::AscendingOrder);
    });
    connect(&AppsModel::instance(), &QAbstractItemModel::dataChanged, this, [this]() {
        invalidateFilter();
        invalidate();
        sort(0, Qt::AscendingOrder);
    });
    sort(0, Qt::AscendingOrder);
}

void FrequentlyUsedProxyModel::setRecentlyOpenedModel(QAbstractItemModel *model)
{
    if (m_recentlyOpenedModel == model)
        return;
    if (m_recentlyOpenedModel)
        disconnect(m_recentlyOpenedModel, nullptr, this, nullptr);
    m_recentlyOpenedModel = model;
    if (m_recentlyOpenedModel) {
        const auto refresh = [this]() {
            invalidateFilter();
            sort(0, Qt::AscendingOrder);
        };
        connect(m_recentlyOpenedModel, &QAbstractItemModel::rowsInserted, this, refresh);
        connect(m_recentlyOpenedModel, &QAbstractItemModel::rowsRemoved, this, refresh);
        connect(m_recentlyOpenedModel, &QAbstractItemModel::modelReset, this, refresh);
        connect(m_recentlyOpenedModel, &QAbstractItemModel::layoutChanged, this, refresh);
    }
    Q_EMIT recentlyOpenedModelChanged();
    invalidateFilter();
}

bool FrequentlyUsedProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    const auto *src = sourceModel();
    if (!src)
        return false;
    const QModelIndex idx = src->index(sourceRow, 0, sourceParent);
    const QString id = src->data(idx, AppsModel::DesktopIdRole).toString();
    if (id.startsWith(QStringLiteral("internal/folders/")))
        return false;
    if (UsagePreferences::instance().pinned().contains(id))
        return true;
    if (m_recentlyOpenedModel) {
        for (int r = 0; r < m_recentlyOpenedModel->rowCount(); ++r) {
            if (m_recentlyOpenedModel->data(m_recentlyOpenedModel->index(r, 0), AppsModel::DesktopIdRole).toString() == id)
                return false;
        }
    }
    return UsagePreferences::instance().canRecommend(id);
}

bool FrequentlyUsedProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const auto *src = sourceModel();
    const QString lid = src->data(left, AppsModel::DesktopIdRole).toString();
    const QString rid = src->data(right, AppsModel::DesktopIdRole).toString();
    const auto &pins = UsagePreferences::instance().pinned();
    const int lp = pins.indexOf(lid);
    const int rp = pins.indexOf(rid);
    if ((lp >= 0) != (rp >= 0))
        return lp >= 0;
    if (lp >= 0 && rp >= 0 && lp != rp)
        return lp < rp;
    const qlonglong ll = src->data(left, AppsModel::LastLaunchedTimeRole).toLongLong();
    const qlonglong rl = src->data(right, AppsModel::LastLaunchedTimeRole).toLongLong();
    if (ll != rl)
        return ll > rl;
    return src->data(left, AppsModel::LaunchedTimesRole).toInt() > src->data(right, AppsModel::LaunchedTimesRole).toInt();
}

// ─────────────────── RecentlyOpenedProxyModel ───────────────────

RecentlyOpenedProxyModel::RecentlyOpenedProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    setDynamicSortFilter(true);
    connect(&UsagePreferences::instance(), &UsagePreferences::changed, this, [this]() {
        invalidateFilter();
        sort(0, Qt::AscendingOrder);
    });
    connect(&AppsModel::instance(), &QAbstractItemModel::dataChanged, this, [this]() {
        invalidateFilter();
        sort(0, Qt::AscendingOrder);
    });
    connect(&AppsModel::instance(), &QAbstractItemModel::modelReset, this, [this]() {
        invalidateFilter();
        sort(0, Qt::AscendingOrder);
    });
    sort(0, Qt::AscendingOrder);
}

bool RecentlyOpenedProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    const auto *src = sourceModel();
    if (!src)
        return false;
    const QModelIndex idx = src->index(sourceRow, 0, sourceParent);
    const QString id = src->data(idx, AppsModel::DesktopIdRole).toString();
    if (id.startsWith(QStringLiteral("internal/")))
        return false;
    if (src->data(idx, m_lastLaunchedTimeRole).toLongLong() <= 0)
        return false;
    return UsagePreferences::instance().showInRecent(id);
}

bool RecentlyOpenedProxyModel::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const auto *src = sourceModel();
    const qlonglong ll = src->data(left, m_lastLaunchedTimeRole).toLongLong();
    const qlonglong rl = src->data(right, m_lastLaunchedTimeRole).toLongLong();
    if (ll != rl)
        return ll > rl;
    const int lt = src->data(left, m_launchedTimesRole).toInt();
    const int rt = src->data(right, m_launchedTimesRole).toInt();
    if (lt != rt)
        return lt > rt;
    return src->data(left, Qt::DisplayRole).toString().localeAwareCompare(
               src->data(right, Qt::DisplayRole).toString()) < 0;
}

// ─────────────────── CountLimitProxyModel ───────────────────

CountLimitProxyModel::CountLimitProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    bindCountNotify(this);
}

void CountLimitProxyModel::setMaxRowCount(int count)
{
    if (m_maxRowCount == count)
        return;
    m_maxRowCount = count;
    Q_EMIT maxRowCountChanged();
    invalidateFilter();
}

void CountLimitProxyModel::setRowOffset(int offset)
{
    offset = qMax(0, offset);
    if (m_rowOffset == offset)
        return;
    m_rowOffset = offset;
    Q_EMIT rowOffsetChanged();
    invalidateFilter();
}

bool CountLimitProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &) const
{
    if (sourceRow < m_rowOffset)
        return false;
    return sourceRow - m_rowOffset < m_maxRowCount;
}

QString CountLimitProxyModel::desktopIdAt(int row) const
{
    if (row < 0 || row >= rowCount())
        return {};
    return data(index(row, 0), AppsModel::DesktopIdRole).toString();
}

// ─────────────────── MultipageSortFilterProxyModel ───────────────────

MultipageSortFilterProxyModel::MultipageSortFilterProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
}

void MultipageSortFilterProxyModel::setFolderId(int id)
{
    if (m_folderId == id)
        return;
    m_folderId = id;
    Q_EMIT filterChanged();
    invalidateFilter();
}

void MultipageSortFilterProxyModel::setPageId(int id)
{
    if (m_pageId == id)
        return;
    m_pageId = id;
    Q_EMIT filterChanged();
    invalidateFilter();
}

void MultipageSortFilterProxyModel::setFilterOnlyMode(bool on)
{
    if (m_filterOnlyMode == on)
        return;
    m_filterOnlyMode = on;
    Q_EMIT filterChanged();
    invalidateFilter();
}

bool MultipageSortFilterProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    const auto *src = sourceModel();
    if (!src)
        return false;
    const QModelIndex idx = src->index(sourceRow, 0, sourceParent);
    const int page = src->data(idx, ItemArrangementProxyModel::PageRole).toInt();
    if (page != m_pageId)
        return false;
    if (m_filterOnlyMode)
        return true;
    const QString folderId = src->data(idx, AppsModel::DesktopIdRole).toString();
    const bool isFolder = folderId.startsWith(QStringLiteral("internal/folders/"));
    if (m_folderId == 0)
        return true; // top-level folder items representation
    return !isFolder;
}

// ─────────────────── ItemsPageModel ───────────────────

ItemsPageModel::ItemsPageModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

void ItemsPageModel::setSourceModel(QAbstractItemModel *model)
{
    if (m_sourceModel == model)
        return;
    if (m_sourceModel) {
        disconnect(m_sourceModel, nullptr, this, nullptr);
    }
    m_sourceModel = model;
    if (m_sourceModel) {
        connect(m_sourceModel, &QAbstractItemModel::modelReset, this, [this]() {
            beginResetModel();
            endResetModel();
        });
        connect(m_sourceModel, &QAbstractItemModel::rowsInserted, this, [this]() {
            beginResetModel();
            endResetModel();
        });
        connect(m_sourceModel, &QAbstractItemModel::rowsRemoved, this, [this]() {
            beginResetModel();
            endResetModel();
        });
    }
    Q_EMIT sourceModelChanged();
    beginResetModel();
    endResetModel();
}

int ItemsPageModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid() || !m_sourceModel)
        return 0;
    return qMax(1, ItemArrangementProxyModel::instance().pageCount(0));
}

QVariant ItemsPageModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= rowCount())
        return {};
    if (role == Qt::DisplayRole)
        return index.row();
    return {};
}
