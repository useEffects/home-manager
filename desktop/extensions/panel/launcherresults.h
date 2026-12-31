#pragma once

#include <QSortFilterProxyModel>
#include <QUrl>

class LauncherResults : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(QString preferredId READ preferredId WRITE setPreferredId NOTIFY preferredIdChanged FINAL)

public:
    explicit LauncherResults(QObject *parent = nullptr) : QSortFilterProxyModel(parent)
    {
        sort(0);
    }

    void setSourceModel(QAbstractItemModel *source) override
    {
        const auto roles = source ? source->roleNames() : QHash<int, QByteArray>{};
        favoriteRole = roles.key("favoriteId", -1);
        urlRole = roles.key("url", -1);
        QSortFilterProxyModel::setSourceModel(source);
    }

    QString preferredId() const { return preferred; }
    void setPreferredId(const QString &id)
    {
        if (preferred == id)
            return;
        preferred = id;
        invalidate();
        Q_EMIT preferredIdChanged();
    }
    Q_SIGNAL void preferredIdChanged();

    Q_INVOKABLE int sourceRow(int row) const { return mapToSource(index(row, 0)).row(); }
    Q_INVOKABLE QString resultId(int row) const { return resultId(mapToSource(index(row, 0))); }

protected:
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override
    {
        if (!preferred.isEmpty()) {
            const bool leftPreferred = resultId(left) == preferred;
            const bool rightPreferred = resultId(right) == preferred;
            if (leftPreferred != rightPreferred)
                return leftPreferred;
        }
        return left.row() < right.row();
    }

private:
    QString resultId(const QModelIndex &source) const
    {
        if (!source.isValid())
            return {};
        const QString favorite = source.data(favoriteRole).toString();
        // Settings results expose their desktop ID as an application URL rather than a favorite.
        return favorite.isEmpty() ? source.data(urlRole).toUrl().toString() : favorite;
    }

    QString preferred;
    int favoriteRole = -1;
    int urlRole = -1;
};
