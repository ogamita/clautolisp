#pragma once
//
// The widget of the OpenDCL list views: a table with columns, or icons.

#include "sexp.hpp"

#include <QFrame>
#include <QListView>
#include <QPointer>
#include <QStandardItemModel>
#include <QStyledItemDelegate>
#include <QTreeView>

#include <functional>

namespace clautolisp {

class ListViewDelegate : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    bool gridLines = false;
    bool showSelectAlways = false;
    // The user begins to edit the label of ROW; it is over, and TEXT is there.
    std::function<void(int row)> begun;
    std::function<void(int row, const QString& text, bool changed)> ended;
    // Close the edit box as it was; return false when there is none.
    bool cancel();
    QWidget* editor() const { return editor_; }

    void paint(QPainter* painter, const QStyleOptionViewItem& option,
               const QModelIndex& index) const override;
    QWidget* createEditor(QWidget* parent, const QStyleOptionViewItem& option,
                          const QModelIndex& index) const override;
    void setModelData(QWidget* editor, QAbstractItemModel* model,
                      const QModelIndex& index) const override;
    void destroyEditor(QWidget* editor, const QModelIndex& index) const override;

private:
    mutable QPointer<QWidget> editor_;
    mutable bool changed_ = false;
};

// Both ways to show the same rows; one of them is visible.
class ListView : public QFrame {
public:
    explicit ListView(QWidget* parent);
    QStandardItemModel* const model;
    QTreeView* const table;
    QListView* const icons;
    // Each has its own: a delegate tells all its views what one of them does.
    ListViewDelegate* const tableDelegate;
    ListViewDelegate* const iconsDelegate;

    bool isTable() const { return isTable_; }
    QAbstractItemView* view() const;
    ListViewDelegate* delegate() const {
        return isTable_ ? tableDelegate : iconsDelegate;
    }
    // STYLE is that of the property ListViewStyle: 0 icons, 1 small icons,
    // 2 a list, 3 a table.
    void setStyleNumber(int style, bool leftToRight);
    void setMultiple(bool multiple);
    void setFullRows(bool full);
    bool fullRows() const { return fullRows_; }
    void setEditable(bool editable);
    bool editable() const { return editable_; }

    void setImages(const QVector<QImage>& images);
    // ROWS is ((TEXT IMAGE)...) for each row.
    void setRows(const SexpList& rows);
    // COLUMNS is (CAPTION JUSTIFICATION WIDTH IMAGE) for each; WIDTH is nil for
    // that of the caption, -1 for that of the cells, -2 for the caption again.
    // Return whether there is such a width.
    bool setColumns(const SexpList& columns);
    QList<int> widths() const;

    QList<int> selectedRows() const;
    void select(const QList<int>& rows);
    // Where AT, a point of WIDGET, is in this one, without its border; and the
    // cell there, one that is not valid for none.
    QPoint placeOf(QWidget* widget, QPoint at) const;
    QModelIndex cellAt(QPoint place) const;

private:
    bool isTable_ = true, fullRows_ = false, editable_ = false;
    int columns_ = 0;
    QVector<QImage> images_;
    // The image NUMBER of the image list goes on ITEM, which keeps its number.
    void setIcon(QStandardItem* item, long long number) const;
    void showIcon(QStandardItem* item) const;
    void prepareItem(QStandardItem* item, int column) const;
    void prepareItems();
};

} // namespace clautolisp
