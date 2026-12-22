#include "opendcl_table.hpp"
#include "opendcl_form.hpp"
#include "opendcl_pictures.hpp"

#include <QCoreApplication>
#include <QHeaderView>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QPainter>
#include <QScrollBar>
#include <QVBoxLayout>

#include <algorithm>
#include <stdexcept>
#include <utility>

namespace clautolisp {

// ---- ListViewDelegate -------------------------------------------------------

void ListViewDelegate::paint(QPainter* painter,
                             const QStyleOptionViewItem& option,
                             const QModelIndex& index) const {
    QStyleOptionViewItem shown(option);
    auto* view = qobject_cast<const QAbstractItemView*>(option.widget);
    if (!showSelectAlways && view && !view->hasFocus()) {
        shown.state &= ~QStyle::State_Selected;
    }
    QStyledItemDelegate::paint(painter, shown, index);
    if (gridLines && qobject_cast<const QTreeView*>(view)) {
        painter->save();
        painter->setPen(option.palette.color(QPalette::Midlight));
        painter->drawLine(option.rect.topRight(), option.rect.bottomRight());
        painter->drawLine(option.rect.bottomLeft(), option.rect.bottomRight());
        painter->restore();
    }
}

QWidget* ListViewDelegate::createEditor(QWidget* parent,
                                        const QStyleOptionViewItem& option,
                                        const QModelIndex& index) const {
    changed_ = false;
    editor_ = QStyledItemDelegate::createEditor(parent, option, index);
    if (begun) begun(index.row());
    return editor_;
}

void ListViewDelegate::setModelData(QWidget* editor, QAbstractItemModel* model,
                                    const QModelIndex& index) const {
    QString before = index.data().toString();
    QStyledItemDelegate::setModelData(editor, model, index);
    if (index.data().toString() != before) changed_ = true;
}

void ListViewDelegate::destroyEditor(QWidget* editor,
                                     const QModelIndex& index) const {
    bool changed = std::exchange(changed_, false);
    editor_ = nullptr;
    QStyledItemDelegate::destroyEditor(editor, index);
    if (index.isValid() && ended) {
        ended(index.row(), index.data().toString(), changed);
    }
}

bool ListViewDelegate::cancel() {
    if (!editor_) return false;
    emit closeEditor(editor_, QAbstractItemDelegate::RevertModelCache);
    return true;
}

// ---- ListView ---------------------------------------------------------------

ListView::ListView(QWidget* parent)
    : QFrame(parent), model(new QStandardItemModel(this)),
      table(new QTreeView(this)), icons(new QListView(this)),
      tableDelegate(new ListViewDelegate(this)),
      iconsDelegate(new ListViewDelegate(this)) {
    auto* layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->addWidget(table);
    layout->addWidget(icons);
    for (QAbstractItemView* view :
         {static_cast<QAbstractItemView*>(table),
          static_cast<QAbstractItemView*>(icons)}) {
        view->setModel(model);
        view->setFrameShape(QFrame::NoFrame);
    }
    table->setItemDelegate(tableDelegate);
    icons->setItemDelegate(iconsDelegate);
    QItemSelectionModel* unused = icons->selectionModel();
    icons->setSelectionModel(table->selectionModel());
    delete unused;
    table->setRootIsDecorated(false);
    table->setItemsExpandable(false);
    table->setUniformRowHeights(true);
    table->header()->setSectionsClickable(true);
    table->header()->setSectionsMovable(false);
    table->header()->setStretchLastSection(false);
    table->header()->setMinimumSectionSize(0);
    icons->setMovement(QListView::Static);
    icons->setResizeMode(QListView::Adjust);
    setMultiple(false);
    setEditable(false);
    setStyleNumber(3, true);
}

QAbstractItemView* ListView::view() const {
    if (isTable_) return table;
    return icons;
}

void ListView::setStyleNumber(int style, bool leftToRight) {
    isTable_ = style < 0 || style > 2;
    table->setVisible(isTable_);
    icons->setVisible(!isTable_);
    setFocusProxy(view());
    // setViewMode changes the others
    icons->setViewMode(style == 0 ? QListView::IconMode : QListView::ListMode);
    icons->setMovement(QListView::Static);
    icons->setResizeMode(QListView::Adjust);
    icons->setWrapping(true);
    icons->setFlow(style == 2 || !leftToRight ? QListView::TopToBottom
                                              : QListView::LeftToRight);
    prepareItems();
}

void ListView::setMultiple(bool multiple) {
    auto mode = multiple ? QAbstractItemView::ExtendedSelection
                         : QAbstractItemView::SingleSelection;
    table->setSelectionMode(mode);
    icons->setSelectionMode(mode);
}

void ListView::setFullRows(bool full) {
    fullRows_ = full;
    table->setSelectionBehavior(full ? QAbstractItemView::SelectRows
                                     : QAbstractItemView::SelectItems);
    table->setAllColumnsShowFocus(full);
    prepareItems();
}

void ListView::setEditable(bool editable) {
    editable_ = editable;
    auto how = editable ? QAbstractItemView::SelectedClicked
                        : QAbstractItemView::NoEditTriggers;
    table->setEditTriggers(how);
    icons->setEditTriggers(how);
}

static const int imageRole = Qt::UserRole + 1;

void ListView::setImages(const QVector<QImage>& images) {
    images_ = images;
    for (int column = 0; column < model->columnCount(); ++column) {
        if (QStandardItem* header = model->horizontalHeaderItem(column)) {
            showIcon(header);
        }
        for (int row = 0; row < model->rowCount(); ++row) {
            if (QStandardItem* item = model->item(row, column)) showIcon(item);
        }
    }
    if (images.isEmpty()) return;
    for (QAbstractItemView* view :
         {static_cast<QAbstractItemView*>(table),
          static_cast<QAbstractItemView*>(icons)}) {
        view->setIconSize(images.first().size());
    }
    table->header()->setIconSize(images.first().size());
}

void ListView::setIcon(QStandardItem* item, long long number) const {
    item->setData(number, imageRole);
    showIcon(item);
}

void ListView::showIcon(QStandardItem* item) const {
    const QVariant kept = item->data(imageRole);
    long long number = kept.isValid() ? kept.toLongLong() : -1;
    item->setIcon(number < 0 || number >= images_.size()
                      ? QIcon()
                      : QIcon(QPixmap::fromImage(
                            images_[static_cast<int>(number)])));
}

// Only the first column is a label; the others select nothing by themselves.
void ListView::prepareItem(QStandardItem* item, int column) const {
    Qt::ItemFlags flags = Qt::ItemIsEnabled;
    if (column == 0) flags |= Qt::ItemIsSelectable | Qt::ItemIsEditable;
    else if (fullRows_) flags |= Qt::ItemIsSelectable;
    item->setFlags(flags);
    if (!isTable_) {
        item->setData(QVariant(), Qt::TextAlignmentRole);
    } else if (QStandardItem* header = model->horizontalHeaderItem(column)) {
        item->setTextAlignment(header->textAlignment());
    }
}

void ListView::prepareItems() {
    for (int row = 0; row < model->rowCount(); ++row) {
        for (int column = 0; column < model->columnCount(); ++column) {
            if (QStandardItem* item = model->item(row, column)) {
                prepareItem(item, column);
            }
        }
    }
}

void ListView::setRows(const SexpList& rows) {
    int down = view()->verticalScrollBar()->value();
    int across = view()->horizontalScrollBar()->value();
    delegate()->cancel();
    model->setRowCount(0);
    int columns = isTable_ ? columns_ : 1;
    // one is there to hold the rows until the columns come
    model->setColumnCount(qMax(1, columns));
    for (const Sexp& row : rows) {
        const SexpList& cells = row.asList();
        QList<QStandardItem*> items;
        for (int column = 0; column < model->columnCount(); ++column) {
            auto* item = new QStandardItem;
            if (static_cast<size_t>(column) < cells.size()) {
                const SexpList& cell =
                    cells[static_cast<size_t>(column)].asList();
                item->setText(decodeText(cell.at(0)));
                setIcon(item, cell.at(1).asInt());
            }
            prepareItem(item, column);
            items.append(item);
        }
        model->appendRow(items);
    }
    table->setColumnHidden(0, isTable_ && columns_ == 0);
    if (isVisible()) {
        view()->scrollToTop();          // which lays the rows out
        view()->verticalScrollBar()->setValue(down);
        view()->horizontalScrollBar()->setValue(across);
    }
}

bool ListView::setColumns(const SexpList& columns) {
    static const Qt::Alignment sides[] = {
        Qt::AlignLeft, Qt::AlignHCenter, Qt::AlignRight};
    columns_ = static_cast<int>(columns.size());
    model->setColumnCount(qMax(1, columns_));
    table->setColumnHidden(0, isTable_ && columns_ == 0);
    bool measured = false;
    for (int i = 0; i < columns_; ++i) {
        const SexpList& column = columns[static_cast<size_t>(i)].asList();
        auto* item = new QStandardItem(decodeText(column.at(0)));
        // that of the first is always on the left, in Windows
        long long side = i == 0 ? 0 : column.at(1).asInt();
        item->setTextAlignment(sides[qBound(0LL, side, 2LL)] | Qt::AlignVCenter);
        setIcon(item, column.at(3).asInt());
        model->setHorizontalHeaderItem(i, item);
    }
    prepareItems();
    for (int i = 0; i < columns_; ++i) {
        const Sexp& width = columns[static_cast<size_t>(i)].asList().at(2);
        long long wide = width.type() == Sexp::Type::Nil ? -2 : width.asInt();
        if (wide < 0) measured = true;
        if (wide == -1) table->resizeColumnToContents(i);
        else if (wide < 0) table->header()->resizeSection(
            i, table->header()->sectionSizeHint(i));
        else table->setColumnWidth(i, static_cast<int>(qMin(wide, 10000LL)));
    }
    return measured;
}

QList<int> ListView::widths() const {
    QList<int> all;
    for (int i = 0; i < columns_; ++i) all.append(table->columnWidth(i));
    return all;
}

QList<int> ListView::selectedRows() const {
    QList<int> rows;
    for (const QModelIndex& index : table->selectionModel()->selectedIndexes()) {
        if (index.column() == 0) rows.append(index.row());
    }
    std::sort(rows.begin(), rows.end());
    return rows;
}

void ListView::select(const QList<int>& rows) {
    QItemSelection all;
    int last = fullRows_ ? model->columnCount() - 1 : 0;
    for (int row : rows) {
        if (row >= 0 && row < model->rowCount()) {
            all.select(model->index(row, 0), model->index(row, last));
        }
    }
    QItemSelectionModel* selection = table->selectionModel();
    selection->select(all, QItemSelectionModel::ClearAndSelect);
    if (!rows.isEmpty()) {
        selection->setCurrentIndex(model->index(rows.first(), 0),
                                   QItemSelectionModel::NoUpdate);
    }
}

QPoint ListView::placeOf(QWidget* widget, QPoint at) const {
    return widget->mapTo(this, at) - contentsRect().topLeft();
}

QModelIndex ListView::cellAt(QPoint place) const {
    QWidget* viewport = view()->viewport();
    QPoint at = viewport->mapFrom(this, place + contentsRect().topLeft());
    return viewport->rect().contains(at) ? view()->indexAt(at) : QModelIndex();
}

// ---- FormPane ---------------------------------------------------------------

namespace {

SexpList cellNumbers(const QModelIndex& cell) {
    return {Sexp::makeInt(cell.row()), Sexp::makeInt(cell.column())};
}

Sexp numbers(const QList<int>& values) {
    SexpList list;
    for (int value : values) list.push_back(Sexp::makeInt(value));
    return list.empty() ? Sexp::makeNil() : Sexp::makeList(std::move(list));
}

} // namespace

void FormPane::makeListView(Control& control) {
    Control* self = &control;
    auto* list = new ListView(this);
    control.widget = list;
    list->setImages(control.spec.images);
    if (control.spec.type == "BLOCK-LIST") list->setStyleNumber(0, true);
    for (QAbstractItemView* view :
         {static_cast<QAbstractItemView*>(list->table),
          static_cast<QAbstractItemView*>(list->icons)}) {
        view->installEventFilter(this);
        view->viewport()->installEventFilter(this);
        if (!control.spec.eventName("MouseMove").isEmpty()) {
            view->viewport()->setMouseTracking(true);
        }
    }
    QItemSelectionModel* selection = list->table->selectionModel();
    connect(selection, &QItemSelectionModel::selectionChanged, this,
            [this, self, list]() {
        if (quiet_) return;
        rowMarked(*self, list->view()->currentIndex().row());
        Sexp rows = numbers(list->selectedRows());
        userChanged(*self, "Selection", rows);
    });
    connect(selection, &QItemSelectionModel::currentChanged, this,
            [this, self](const QModelIndex& now) {
        if (!quiet_) rowMarked(*self, now.row());
    });
    QHeaderView* header = list->table->header();
    connect(header, &QHeaderView::sectionClicked, this,
            [this, self](int column) {
        userEvent(*self, "ColumnClick", {Sexp::makeInt(column)});
    });
    connect(header, &QHeaderView::sectionResized, this, [this, self, list]() {
        if (quiet_) return;
        userChanged(*self, "ColumnWidths", numbers(list->widths()));
    });
    auto begun = [this, self](int row) {
        userEvent(*self, "BeginLabelEdit", {Sexp::makeInt(row)});
    };
    auto ended = [this, self](int row, const QString& text, bool changed) {
        Sexp label = Sexp::makeString(text.toStdString());
        if (changed) {
            reporter_.changed(fid_, self->spec.id, "ItemText",
                              Sexp::makeList({Sexp::makeInt(row), label}));
        }
        userEvent(*self, "EndLabelEdit", {label, Sexp::makeInt(row)});
    };
    for (ListViewDelegate* delegate :
         {list->tableDelegate, list->iconsDelegate}) {
        delegate->begun = begun;
        delegate->ended = ended;
    }
}

// The user has gone to ROW.
void FormPane::rowMarked(Control& control, int row) {
    if (control.spec.integer("SelectionMark", -1) == row) return;
    userChanged(control, "SelectionMark", Sexp::makeInt(row));
}

void FormPane::applyListView(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* list = static_cast<ListView*>(control.widget);
    auto value = [&spec, &key]() {
        // a copy: SPEC can change while it is used
        const Sexp value = spec.properties.value(key).value;
        return value.type() == Sexp::Type::List ? value.asList() : SexpList();
    };
    if (key == "rows") {
        list->setRows(value());
        control.spec.set("Selection", Sexp::makeNil());
        control.spec.set("SelectionMark", Sexp::makeInt(-1));
    } else if (key == "columns") {
        bool measured = list->setColumns(value());
        const Sexp rows = spec.properties.value("rows").value;
        if (rows.type() == Sexp::Type::List && !rows.asList().empty() &&
            list->model->columnCount() > 0) {
            // cells of the new columns
            QList<int> selected = list->selectedRows();
            list->setRows(rows.asList());
            list->select(selected);
        }
        if (measured) {
            reporter_.changed(fid_, spec.id, "ColumnWidths",
                              numbers(list->widths()));
        }
    } else if (key == "selection") {
        QList<int> rows;
        for (const Sexp& row : value()) {
            rows.append(static_cast<int>(row.asInt()));
        }
        list->select(rows);
    } else if (key == "selectionmark") {
        QModelIndex row = list->model->index(
            static_cast<int>(spec.integer("SelectionMark", -1)), 0);
        if (row.isValid()) {
            list->table->selectionModel()->setCurrentIndex(
                row, QItemSelectionModel::NoUpdate);
            list->view()->scrollTo(row);
        }
    } else if (key == "blockscenes") {
        applyBlockScenes(control);
    } else if (spec.type == "BLOCK-LIST" &&
               (key == "blockliststyle" || key == "iconalignment")) {
        list->setStyleNumber(spec.integer("BlockListStyle") == 1 ? 2 : 0,
                             spec.integer("IconAlignment") == 0);
    } else if (key == "listviewstyle" || key == "iconalignment") {
        list->setStyleNumber(static_cast<int>(spec.integer("ListViewStyle", 3)),
                             spec.integer("IconAlignment") == 0);
    } else if (key == "columnheader") {
        list->table->setHeaderHidden(!spec.flag("ColumnHeader"));
    } else if (key == "gridlines") {
        list->tableDelegate->gridLines = spec.flag("GridLines");
        list->table->viewport()->update();
    } else if (key == "showselectalways") {
        list->tableDelegate->showSelectAlways =
            list->iconsDelegate->showSelectAlways = spec.flag("ShowSelectAlways");
        list->view()->viewport()->update();
    } else if (key == "fullrowselect") {
        QList<int> rows = list->selectedRows();
        list->setFullRows(spec.flag("FullRowSelect"));
        list->select(rows);
    } else if (key == "multipleselection") {
        list->setMultiple(spec.flag("MultipleSelection"));
    } else if (key == "editlabels") {
        list->setEditable(spec.flag("EditLabels"));
    } else if (key == "labelwrap") {
        list->icons->setWordWrap(spec.flag("LabelWrap"));
    } else if (key == "iconxspacing" || key == "iconyspacing" ) {
        int across = static_cast<int>(spec.integer("IconXSpacing"));
        int down = static_cast<int>(spec.integer("IconYSpacing"));
        const bool blocks = spec.type == "BLOCK-LIST";
        if (across > 0 && down > 0 &&
            (blocks ? spec.integer("BlockListStyle") != 1
                    : spec.integer("ListViewStyle", 3) == 0)) {
            QSize image = blocks ? QSize(32, 32)
                : spec.images.isEmpty() ? QSize(0, 0)
                                                : spec.images.first().size();
            list->icons->setGridSize(image + QSize(across, down));
        }
    }
}

// What the user does in CONTROL, to its table or to its icons: OBJECT is one of
// them, or what they show their rows in. Return whether nothing else is to be
// done.
bool FormPane::listViewEvent(Control& control, QObject* object, QEvent* event) {
    auto* list = static_cast<ListView*>(control.widget);
    auto* widget = static_cast<QWidget*>(object);
    // Have the widget do what it does with EVENT, before the program hears of it.
    auto pass = [this, object, event]() {
        QEvent* outer = std::exchange(passing_, event);
        QCoreApplication::sendEvent(object, event);
        passing_ = outer;
    };
    if (widget == list->view()->viewport()) {
        auto* what = dynamic_cast<QMouseEvent*>(event);
        if (!what) return false;
        QPoint at = list->placeOf(widget, what->position().toPoint());
        int button = buttonNumber(what->button());
        SexpList place{flagsOf(what->buttons(), what->modifiers()),
                       Sexp::makeInt(at.x()), Sexp::makeInt(at.y())};
        SexpList pressed = place;
        pressed.insert(pressed.begin(), Sexp::makeInt(button));
        QModelIndex cell = list->cellAt(at);
        bool left = what->button() == Qt::LeftButton;
        const bool blocks = control.spec.type == "BLOCK-LIST";
        auto numbersOf = [blocks](const QModelIndex& cell) {
            return blocks ? SexpList{Sexp::makeInt(cell.row())}
                          : cellNumbers(cell);
        };
        switch (event->type()) {
            case QEvent::MouseMove:
                userEvent(control, "MouseMove", place);
                return false;
            case QEvent::MouseButtonPress:
                if (!button) return false;
                userEvent(control, "MouseDown", pressed);
                control.pressed = true;
                return false;
            case QEvent::MouseButtonDblClick:
                if (!button) return false;
                userEvent(control, "MouseDown", pressed);
                control.pressed = false;
                pass();
                if (blocks && left) {   // wherever it is
                    userEvent(control, "DblClicked",
                              {Sexp::makeInt(list->selectedRows().value(0, -1))});
                } else if (cell.isValid() && button <= 2) {
                    userEvent(control, left ? "DblClicked" : "RightDblClick",
                              numbersOf(cell));
                }
                return true;
            case QEvent::MouseButtonRelease:
                if (!button) return false;
                pass();
                if (std::exchange(control.pressed, false) && cell.isValid() &&
                    button <= 2) {
                    userEvent(control, left ? "Clicked" : "RightClick",
                              numbersOf(cell));
                }
                userEvent(control, "MouseUp", pressed);
                return true;
            default: return false;
        }
    }
    if (widget != list->view()) return false;
    if (event->type() == QEvent::FocusIn || event->type() == QEvent::FocusOut) {
        // Qt then makes a row the current one, which the user has not done.
        bool wasQuiet = std::exchange(quiet_, true);
        pass();
        quiet_ = wasQuiet;
        list->view()->viewport()->update();
        if (static_cast<QFocusEvent*>(event)->reason() != Qt::PopupFocusReason) {
            userEvent(control, event->type() == QEvent::FocusIn ? "SetFocus"
                                                                : "KillFocus");
        }
        return true;
    }
    if (event->type() != QEvent::KeyPress &&
        event->type() != QEvent::KeyRelease) {
        return false;
    }
    // Enter comes here from the edit box of a label too.
    if (list->delegate()->editor()) return true;
    auto* what = static_cast<QKeyEvent*>(event);
    bool down = event->type() == QEvent::KeyPress;
    // As in Windows, Enter and Esc come here only when the program waits for keys.
    bool all = false;
    for (const char* name : {"ReturnPressed", "KeyDown", "KeyUp"}) {
        if (!control.spec.eventName(name).isEmpty()) all = true;
    }
    int key = what->key();
    bool enter = key == Qt::Key_Return || key == Qt::Key_Enter;
    if ((enter || key == Qt::Key_Escape) && !all) {
        event->ignore();
        return true;
    }
    keyHandled(control, *what);
    if (down && enter) userEvent(control, "ReturnPressed");
    return enter || key == Qt::Key_Escape;
}

Sexp FormPane::callListView(Control& control, const QString& name,
                            const SexpList& arguments) {
    auto* list = static_cast<ListView*>(control.widget);
    auto argument = [&arguments](size_t i) {
        return static_cast<int>(arguments.at(i).asInt());
    };
    if (name == "getcolumnwidth") {
        return Sexp::makeInt(list->widths().value(argument(0), 0));
    }
    if (name == "calccolumnwidth") {
        return Sexp::makeInt(list->view()->fontMetrics().horizontalAdvance(
            decodeText(arguments.at(0))));
    }
    if (name == "hitpointtest") {
        QModelIndex cell = list->cellAt(QPoint(argument(0), argument(1)));
        return cell.isValid() ? Sexp::makeList(cellNumbers(cell))
                              : Sexp::makeNil();
    }
    if (name == "startlabeledit") {
        QModelIndex label = list->model->index(argument(0), 0);
        list->view()->setFocus();
        if (label.isValid() && list->editable()) list->view()->edit(label);
        return Sexp::makeBool(true);
    }
    if (name == "cancellabeledit") {
        return Sexp::makeBool(list->delegate()->cancel());
    }
    if (name == "arrange") {
        list->icons->doItemsLayout();
        return Sexp::makeBool(true);
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
