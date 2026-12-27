#pragma once
//
// The widget of the OpenDCL grids: a table whose cells the user edits, each in
// the way its style wants.

#include "opendcl_lists.hpp"
#include "sexp.hpp"

#include <QAbstractTableModel>
#include <QImage>
#include <QPixmap>
#include <QPointer>
#include <QTableView>

#include <functional>

namespace clautolisp {

// What the program says of a cell. The numbers of the styles are those of the
// property ColumnStyleList.
struct GridCell {
    QString text;
    int style = -1;
    int image = -1;                     // that when it is not checked
    bool checked = false;
    int whenChecked = -1;               // the image then, for the style 3
    QPixmap layer;                      // what it shows of the layer it names
};

class GridModel : public QAbstractTableModel {
public:
    struct Column {
        QString caption;
        Qt::Alignment side;
        QIcon icon;
    };
    using QAbstractTableModel::QAbstractTableModel;
    QVector<QVector<GridCell>> rows;
    QVector<Column> columns;

    void replace(QVector<QVector<GridCell>> newRows);
    void replaceColumns(QVector<Column> newColumns);
    // The cell there, or null.
    GridCell* at(int row, int column);
    const GridCell* at(int row, int column) const;
    void changed(int row, int column);

    int rowCount(const QModelIndex& parent = {}) const override;
    int columnCount(const QModelIndex& parent = {}) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QVariant headerData(int section, Qt::Orientation orientation,
                        int role) const override;
};

class Grid : public QTableView {
public:
    explicit Grid(QWidget* parent);
    GridModel* const cells;

    // How it tells what the user does. EVENT returns whether the program has a
    // handler for it.
    std::function<bool(const QString& name, SexpList arguments)> event_;
    std::function<void(const QString& name, const Sexp& value)> changed_;
    // Tell an event and call THEN once its handler has run; or have the items of
    // a cell, ((TEXT VALUE)...).
    std::function<void(const QString& name, SexpList arguments,
                       std::function<void(const Sexp&)> then)> ask_;
    std::function<void(int row, int column,
                       std::function<void(const Sexp&)> then)> askItems_;
    // A key goes up or down; return whether the program has a handler for it.
    std::function<bool(const QKeyEvent& what)> key_;
    std::function<bool()> wantsAllKeys_;

    void setImages(const QVector<QImage>& images);
    // As ListView: see opendcl_table.hpp. A cell is TEXT or (TEXT STYLE IMAGE
    // CHECKED OTHER).
    void setRows(const SexpList& rows);
    bool setColumns(const SexpList& columns);
    QList<int> widths() const;
    void setCell(int row, int column, const Sexp& cell);
    void setRowHeight(int height);
    void setRowHeader(bool header);
    void setGridLines(bool lines);
    // COLOR, or an invalid one for none, of every second row or column.
    void setAlternate(const QColor& color, bool columns);

    // The current cell; the whole row when COLUMN is -1.
    void setCurrent(int row, int column);
    int currentRow() const { return row_; }
    int currentColumn() const { return column_; }
    void startEditing();
    // End editing, and give the cell what the user has typed if KEEP. Return
    // whether something was edited.
    bool endEditing(bool keep);
    QWidget* editor() const { return editor_; }

    QPoint placeOf(QWidget* widget, QPoint at) const;
    QModelIndex cellAt(QPoint place) const;
    void paintCell(QPainter* painter, const QRect& all, int row,
                   int column) const;

    bool eventFilter(QObject* object, QEvent* event) override;

protected:
    void mousePressEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void mouseDoubleClickEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void keyReleaseEvent(QKeyEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void showEvent(QShowEvent* event) override;
    bool focusNextPrevChild(bool next) override;

private:
    QVector<QImage> images_;
    bool rowHeader_ = false, gridLines_ = false;
    QColor alternate_;
    bool alternateColumns_ = false;
    int row_ = -1, column_ = -1;
    bool quiet_ = false;                // the program changes it
    bool pressed_ = false;
    bool inside_ = false;               // the focus is here or in the editor
    // What is edited: between the event BeginLabelEdit and EndLabelEdit. The
    // editor can come later, when the program has answered, or never.
    bool editing_ = false;
    int editRow_ = -1, editColumn_ = -1;
    unsigned edition_ = 0;              // to know a late answer
    bool choosing_ = false;             // a file, in a dialog
    bool editWhenShown_ = false;
    QPointer<QWidget> editor_;

    bool isRowHeader(int column) const { return rowHeader_ && column == 0; }
    void goTo(int row, int column);     // the user does
    void openEditor();
    void openCombo(int style, const Sexp& items);
    void openButton(int style);
    void chooseFile(bool folder, const Sexp& items);
    void chooseCellColor(bool trueColors);
    void placeEditor(QWidget* editor, bool button = false);
    QString textOf(QWidget* editor) const;
    void keepText(const QString& text);
    void focusChanged();
    QColor colorOf(const GridCell& cell) const;
    int contentWidth(int row, int column) const;
    SexpList mousePlace(QMouseEvent* event) const;
};

} // namespace clautolisp
