#include "opendcl_grid.hpp"
#include "opendcl_colors.hpp"
#include "opendcl_form.hpp"

#include <QApplication>
#include <QDateTimeEdit>
#include <QDir>
#include <QFileDialog>
#include <QHeaderView>
#include <QLineEdit>
#include <QMouseEvent>
#include <QPainter>
#include <QPlainTextEdit>
#include <QScrollBar>
#include <QStyledItemDelegate>
#include <QTimer>
#include <QToolButton>
#include <QValidator>

#include <stdexcept>
#include <utility>

namespace clautolisp {

// ---- GridModel --------------------------------------------------------------

void GridModel::replace(QVector<QVector<GridCell>> newRows) {
    beginResetModel();
    rows = std::move(newRows);
    endResetModel();
}

void GridModel::replaceColumns(QVector<Column> newColumns) {
    beginResetModel();
    columns = std::move(newColumns);
    endResetModel();
}

const GridCell* GridModel::at(int row, int column) const {
    if (row < 0 || row >= rows.size() || column < 0 ||
        column >= columns.size() || column >= rows[row].size()) {
        return nullptr;
    }
    return &rows[row][column];
}

GridCell* GridModel::at(int row, int column) {
    const GridModel* same = this;
    // so that ROWS is not shared any more
    return same->at(row, column) ? &rows[row][column] : nullptr;
}

void GridModel::changed(int row, int column) {
    QModelIndex cell = index(row, column);
    emit dataChanged(cell, cell);
}

int GridModel::rowCount(const QModelIndex& parent) const {
    return parent.isValid() ? 0 : static_cast<int>(rows.size());
}

int GridModel::columnCount(const QModelIndex& parent) const {
    return parent.isValid() ? 0 : static_cast<int>(columns.size());
}

QVariant GridModel::data(const QModelIndex& index, int role) const {
    // for screen readers: Grid paints the cells itself
    const GridCell* cell = at(index.row(), index.column());
    if (cell && role == Qt::DisplayRole && cell->style != 12) {
        return cell->text;
    }
    return QVariant();
}

QVariant GridModel::headerData(int section, Qt::Orientation orientation,
                               int role) const {
    if (orientation != Qt::Horizontal || section < 0 ||
        section >= columns.size()) {
        return QVariant();
    }
    const Column& column = columns[section];
    if (role == Qt::DisplayRole) return column.caption;
    if (role == Qt::DecorationRole && !column.icon.isNull()) return column.icon;
    if (role == Qt::TextAlignmentRole) {
        // that of the first is always on the left, in Windows
        return int((section == 0 ? Qt::AlignLeft : column.side) |
                   Qt::AlignVCenter);
    }
    return QVariant();
}

// ---- Grid: what it shows ----------------------------------------------------

namespace {

const int border = 4;                   // around what a cell shows
const int box = 14;                     // the side of a check box

class GridDelegate : public QStyledItemDelegate {
public:
    explicit GridDelegate(Grid* grid) : QStyledItemDelegate(grid), grid_(grid) {}
    void paint(QPainter* painter, const QStyleOptionViewItem& option,
               const QModelIndex& index) const override {
        painter->save();
        painter->setClipRect(option.rect);
        grid_->paintCell(painter, option.rect, index.row(), index.column());
        painter->restore();
    }
private:
    Grid* grid_;
};

Sexp number(long long value) { return Sexp::makeInt(value); }

SexpList itemsOf(const Sexp& list) {
    return list.type() == Sexp::Type::List ? list.asList() : SexpList();
}

bool showsColor(int style) { return style == 20 || style == 30 || style == 31; }

// How much of a cell its picture takes, without the space around it.
int pictureWidth(const GridCell& cell, const QVector<QImage>& images) {
    if (cell.style == 1 || cell.style == 2 || showsColor(cell.style)) return box;
    if (cell.style == 32) return 48;
    if (!cell.layer.isNull()) return cell.layer.width();
    int image = cell.style == 3 && cell.checked ? cell.whenChecked : cell.image;
    return image >= 0 && image < images.size() ? images[image].width() : 0;
}

} // namespace

Grid::Grid(QWidget* parent) : QTableView(parent), cells(new GridModel(this)) {
    setModel(cells);
    setItemDelegate(new GridDelegate(this));
    setSelectionMode(QAbstractItemView::NoSelection);
    setEditTriggers(QAbstractItemView::NoEditTriggers);
    setShowGrid(false);
    setCornerButtonEnabled(false);
    setTabKeyNavigation(false);
    setHorizontalScrollMode(QAbstractItemView::ScrollPerPixel);
    verticalHeader()->hide();
    verticalHeader()->setMinimumSectionSize(1);
    verticalHeader()->setSectionResizeMode(QHeaderView::Fixed);
    setRowHeight(0);
    QHeaderView* header = horizontalHeader();
    header->setMinimumSectionSize(0);
    header->setSectionsClickable(true);
    header->setSectionsMovable(false);
    header->setStretchLastSection(false);
    header->setHighlightSections(false);
    connect(header, &QHeaderView::sectionPressed, this,
            [this]() { endEditing(true); });
    connect(header, &QHeaderView::sectionClicked, this, [this](int column) {
        event_("ColumnClick", {number(column)});
    });
    connect(header, &QHeaderView::sectionResized, this, [this]() {
        if (quiet_) return;
        endEditing(true);
        SexpList all;
        for (int width : widths()) all.push_back(number(width));
        changed_("ColumnWidths", Sexp::makeList(std::move(all)));
    });
    auto scrolled = [this]() { if (!quiet_) endEditing(true); };
    connect(verticalScrollBar(), &QScrollBar::valueChanged, this, scrolled);
    connect(horizontalScrollBar(), &QScrollBar::valueChanged, this, scrolled);
}

void Grid::setImages(const QVector<QImage>& images) {
    images_ = images;
    if (!images.isEmpty()) {
        horizontalHeader()->setIconSize(images.first().size());
    }
}

static GridCell decodeCell(const Sexp& form, const QPalette& palette) {
    GridCell cell;
    if (form.type() != Sexp::Type::List) {
        cell.text = decodeText(form);
        return cell;
    }
    const SexpList& parts = form.asList();
    auto part = [&parts](size_t i, int none) {
        return i < parts.size() ? static_cast<int>(parts[i].asInt()) : none;
    };
    cell.text = decodeText(parts.at(0));
    cell.style = part(1, -1);
    cell.image = part(2, -1);
    cell.checked = parts.size() > 3 && isTrue(parts[3]);
    cell.whenChecked = part(4, -1);
    if (parts.size() > 5) {
        if (auto layer = decodeLayer(parts[5], palette)) {
            cell.layer = layerPicture(*layer);
        }
    }
    return cell;
}

void Grid::setRows(const SexpList& rows) {
    QVector<QVector<GridCell>> all;
    all.reserve(static_cast<int>(rows.size()));
    for (const Sexp& row : rows) {
        QVector<GridCell> line;
        for (const Sexp& cell : itemsOf(row)) {
            line.append(decodeCell(cell, palette()));
        }
        all.append(line);
    }
    bool wasQuiet = std::exchange(quiet_, true);
    int down = verticalScrollBar()->value();
    int across = horizontalScrollBar()->value();
    QList<int> before = widths();
    cells->replace(std::move(all));
    for (int i = 0; i < before.size(); ++i) setColumnWidth(i, before[i]);
    if (isVisible()) {
        executeDelayedItemsLayout();
        updateGeometries();
        verticalScrollBar()->setValue(down);
        horizontalScrollBar()->setValue(across);
    }
    quiet_ = wasQuiet;
    // an editor stays as long as its cell
    if (editing_ && !cells->at(editRow_, editColumn_)) endEditing(false);
}

void Grid::setCell(int row, int column, const Sexp& cell) {
    if (GridCell* old = cells->at(row, column)) {
        *old = decodeCell(cell, palette());
        cells->changed(row, column);
    }
}

bool Grid::setColumns(const SexpList& columns) {
    static const Qt::Alignment sides[] = {
        Qt::AlignLeft, Qt::AlignHCenter, Qt::AlignRight};
    endEditing(true);
    QVector<GridModel::Column> all;
    for (const Sexp& form : columns) {
        const SexpList& parts = form.asList();
        GridModel::Column column;
        column.caption = decodeText(parts.at(0));
        column.side = sides[qBound(0LL, parts.at(1).asInt(), 2LL)];
        long long image = parts.at(3).asInt();
        if (image >= 0 && image < images_.size()) {
            column.icon = QIcon(QPixmap::fromImage(
                images_[static_cast<int>(image)]));
        }
        all.append(column);
    }
    bool wasQuiet = std::exchange(quiet_, true);
    cells->replaceColumns(std::move(all));
    bool measured = false;
    for (int i = 0; i < cells->columnCount(); ++i) {
        const Sexp& width = columns[static_cast<size_t>(i)].asList().at(2);
        long long wide = width.type() == Sexp::Type::Nil ? -2 : width.asInt();
        if (wide < 0) measured = true;
        if (wide == -1) {               // that of the cells
            wide = 0;
            for (int row = 0; row < cells->rowCount(); ++row) {
                wide = qMax<long long>(wide, contentWidth(row, i));
            }
        } else if (wide < 0) {
            wide = horizontalHeader()->fontMetrics().horizontalAdvance(
                       cells->columns[i].caption) + 20;
        }
        setColumnWidth(i, static_cast<int>(qMin(wide, 10000LL)));
    }
    quiet_ = wasQuiet;
    return measured;
}

QList<int> Grid::widths() const {
    QList<int> all;
    for (int i = 0; i < cells->columnCount(); ++i) all.append(columnWidth(i));
    return all;
}

int Grid::contentWidth(int row, int column) const {
    const GridCell* cell = cells->at(row, column);
    if (!cell) return 0;
    int picture = pictureWidth(*cell, images_);
    return fontMetrics().horizontalAdvance(cell->text) + 2 * border +
           (picture ? picture + border : 0);
}

void Grid::setRowHeight(int height) {
    verticalHeader()->setDefaultSectionSize(height > 0 ? qMin(height, 1000)
                                                       : 24);
}

void Grid::setRowHeader(bool header) {
    rowHeader_ = header;
    viewport()->update();
}

void Grid::setGridLines(bool lines) {
    gridLines_ = lines;
    viewport()->update();
}

void Grid::setAlternate(const QColor& color, bool columns) {
    alternate_ = color;
    alternateColumns_ = columns;
    viewport()->update();
}

// The colour a cell of colours has: the number, or red, green and blue.
QColor Grid::colorOf(const GridCell& cell) const {
    if (cell.image > 0 && cell.image < 256) {
        return openDclColor(cell.image, palette());
    }
    QStringList parts = cell.text.split(',');
    if (cell.image < 0 && parts.size() == 3) {
        return QColor(qBound(0, parts[0].trimmed().toInt(), 255),
                      qBound(0, parts[1].trimmed().toInt(), 255),
                      qBound(0, parts[2].trimmed().toInt(), 255));
    }
    int color = cell.image < 0 ? cell.text.toInt() : 0;
    // ByLayer and ByBlock have no colour of their own
    return color > 0 && color < 256 ? openDclColor(color, palette())
                                    : QColor(Qt::white);
}

void Grid::paintCell(QPainter* painter, const QRect& all, int row,
                     int column) const {
    const GridCell none;
    const GridCell* found = cells->at(row, column);
    const GridCell& cell = found ? *found : none;
    QPalette::ColorGroup group = isEnabled() ? QPalette::Active
                                             : QPalette::Disabled;
    bool header = isRowHeader(column);
    if (header) {
        QStyleOptionHeader option;
        option.initFrom(this);
        option.rect = all;
        option.orientation = Qt::Vertical;
        style()->drawControl(QStyle::CE_HeaderSection, &option, painter, this);
    } else {
        QColor back = palette().color(group, QPalette::Base);
        bool other = alternateColumns_ ? column % 2 != (rowHeader_ ? 1 : 0)
                                       : row % 2 != 0;
        if (other && alternate_.isValid() && isEnabled()) back = alternate_;
        painter->fillRect(all, back);
        if (gridLines_) {
            painter->setPen(palette().color(QPalette::Midlight));
            painter->drawLine(all.bottomLeft(), all.bottomRight());
            painter->drawLine(all.topRight(), all.bottomRight());
        }
    }
    QRect picture(all.left() + border, all.top() + border, box, box);
    int wide = pictureWidth(cell, images_);
    if (cell.text.isEmpty() && !showsColor(cell.style) && cell.style != 32) {
        picture.moveLeft(all.left() + (all.width() - wide) / 2);
    }
    if (cell.style == 1 || cell.style == 2) {
        QStyleOptionButton option;
        option.initFrom(this);
        option.rect = picture;
        option.state &= ~(QStyle::State_HasFocus | QStyle::State_MouseOver);
        option.state |= cell.checked ? QStyle::State_On : QStyle::State_Off;
        style()->drawPrimitive(cell.style == 1
                                   ? QStyle::PE_IndicatorCheckBox
                                   : QStyle::PE_IndicatorRadioButton,
                               &option, painter, this);
    } else if (showsColor(cell.style)) {
        painter->fillRect(picture, colorOf(cell));
        painter->setPen(Qt::black);
        painter->drawRect(picture.adjusted(0, 0, -1, -1));
    } else if (cell.style == 32) {
        // as thick as on a screen of 96 dots an inch
        int thick = qBound(1, qRound(cell.image * 96 / 2540.0), box);
        painter->fillRect(picture.left(), picture.top() + (box - thick) / 2,
                          wide, thick, palette().color(group, QPalette::Text));
    } else if (!cell.layer.isNull()) {
        painter->drawPixmap(picture.topLeft(), cell.layer);
    } else if (wide) {
        int image = cell.style == 3 && cell.checked ? cell.whenChecked
                                                    : cell.image;
        painter->drawImage(picture.left() - border + 1, all.top() + 1,
                           images_[image]);
    }
    if (!cell.text.isEmpty()) {
        QRect place = all.adjusted(border + (wide ? wide + border : 0), border,
                                   -border, 0);
        QFontMetrics metrics = fontMetrics();
        QString text = cell.style == 12 ? QString(cell.text.size(), '*')
                                        : cell.text;
        int flags = Qt::AlignTop | Qt::TextWordWrap;
        if (all.height() < 2 * metrics.height() + 1) {
            flags = Qt::AlignTop | Qt::TextSingleLine;
            text = metrics.elidedText(text, Qt::ElideRight, place.width());
        }
        painter->setPen(palette().color(group, header ? QPalette::ButtonText
                                                      : QPalette::Text));
        painter->drawText(place, flags | int(cells->columns[column].side), text);
    }
    if (row == row_ && (column == column_ || column_ == -1)) {
        painter->setPen(QPen(palette().color(QPalette::Text), 1, Qt::DotLine));
        QRect mark = all.adjusted(1, 1, -2, -2);
        if (column_ >= 0) {
            painter->drawRect(mark);
        } else {                        // around the whole row
            int left = column == 0 ? mark.left() : all.left();
            bool last = column == cells->columnCount() - 1;
            int right = last ? mark.right() : all.right();
            painter->drawLine(left, mark.top(), right, mark.top());
            painter->drawLine(left, mark.bottom(), right, mark.bottom());
            if (column == 0) painter->drawLine(mark.topLeft(), mark.bottomLeft());
            if (last) painter->drawLine(mark.topRight(), mark.bottomRight());
        }
    }
}

// ---- Grid: the current cell -------------------------------------------------

QPoint Grid::placeOf(QWidget* widget, QPoint at) const {
    return widget->mapTo(this, at) - contentsRect().topLeft();
}

QModelIndex Grid::cellAt(QPoint place) const {
    QPoint at = viewport()->mapFrom(this, place + contentsRect().topLeft());
    return viewport()->rect().contains(at) ? indexAt(at) : QModelIndex();
}

void Grid::setCurrent(int row, int column) {
    endEditing(true);
    row_ = row;
    column_ = column;
    QModelIndex cell = cells->index(row, qMax(0, column));
    if (cell.isValid()) {
        bool wasQuiet = std::exchange(quiet_, true);
        int across = horizontalScrollBar()->value();
        scrollTo(cell);
        if (column < 0) horizontalScrollBar()->setValue(across);
        quiet_ = wasQuiet;
    }
    viewport()->update();
}

void Grid::goTo(int row, int column) {
    if (isRowHeader(column)) column = -1;
    bool same = row == row_ && column == column_;
    setCurrent(row, column);
    if (same) return;
    SexpList place{number(row), number(column)};
    changed_("CurrentCell", Sexp::makeList(place));
    event_("SelChanged", place);
}

// ---- Grid: editing ----------------------------------------------------------

void Grid::startEditing() {
    if (!isVisible()) {
        editWhenShown_ = true;
        return;
    }
    if (editing_ && editRow_ == row_ && editColumn_ == column_) return;
    endEditing(true);
    if (!cells->at(row_, column_)) return;
    if (isRowHeader(column_)) return;
    editing_ = true;
    editRow_ = row_;
    editColumn_ = column_;
    unsigned edition = ++edition_;
    // The program can still change the cell then, and what can be chosen in it.
    QPointer<Grid> self(this);
    ask_("BeginLabelEdit", {number(row_), number(column_)},
         [self, edition](const Sexp&) {
        if (self && self->editing_ && self->edition_ == edition) {
            self->openEditor();
        }
    });
}

bool Grid::endEditing(bool keep) {
    if (!editing_) return false;
    editing_ = false;
    choosing_ = false;
    ++edition_;
    SexpList place{number(editRow_), number(editColumn_)};
    if (editor_) {
        QWidget* editor = editor_;
        editor_ = nullptr;
        if (auto* combo = dynamic_cast<ComboBox*>(editor)) {
            combo->closed = nullptr;
            combo->hidePopup();
        }
        // also when the window is not the active one
        QWidget* focus = window()->focusWidget();
        bool hadFocus = focus == editor || editor->isAncestorOf(focus);
        if (keep) keepText(textOf(editor));
        editor->removeEventFilter(this);
        if (hadFocus) setFocus();
        editor->hide();
        editor->deleteLater();          // it can be what has called this
    }
    event_("EndLabelEdit", place);
    focusChanged();
    return true;
}

// TEXT is that of the cell being edited, or of the one just edited.
void Grid::keepText(const QString& text) {
    GridCell* cell = cells->at(editRow_, editColumn_);
    if (!cell || cell->text == text) return;
    cell->text = text;
    cells->changed(editRow_, editColumn_);
    changed_("CellText",
             Sexp::makeList({number(editRow_), number(editColumn_),
                             Sexp::makeString(text.toStdString())}));
}

QString Grid::textOf(QWidget* editor) const {
    const GridCell* cell = cells->at(editRow_, editColumn_);
    if (!cell) return QString();
    if (auto* line = qobject_cast<QLineEdit*>(editor)) {
        QString text = line->text();
        if (cell->style == 17 && !text.isEmpty() && !text.endsWith('%')) {
            text += '%';
        }
        return text;
    }
    if (auto* lines = qobject_cast<QPlainTextEdit*>(editor)) {
        return lines->toPlainText().replace("\n", "\r\n");
    }
    if (auto* date = qobject_cast<QDateTimeEdit*>(editor)) return date->text();
    if (auto* combo = qobject_cast<QComboBox*>(editor)) {
        // none chosen: what was there
        if (combo->isEditable() || combo->currentIndex() >= 0) {
            return combo->currentText();
        }
    }
    return cell->text;
}

void Grid::placeEditor(QWidget* editor, bool button) {
    QRect all = visualRect(cells->index(editRow_, editColumn_));
    editor_ = editor;
    editor->setGeometry(button ? QRect(all.right() - 23, all.top() + 1, 22,
                                       qMax(1, all.height() - 3))
                               : all.adjusted(1, 1, -2, -2));
    editor->setFont(font());
    editor->installEventFilter(this);
    editor->show();
    editor->setFocus();
}

void Grid::openEditor() {
    GridCell* cell = cells->at(editRow_, editColumn_);
    if (!cell) {
        endEditing(false);
        return;
    }
    // For the characters the user can type: see makeFilter.
    static const QHash<int, int> filters = {
        {7, 1}, {8, 2}, {9, 3}, {10, 5}, {11, 6}, {14, 9}, {17, 10}, {42, 4}};
    int style = cell->style;
    switch (style) {
        case 1: case 2: case 3:
            if (style != 2 || !cell->checked) {
                cell->checked = !cell->checked;
                cells->changed(editRow_, editColumn_);
                changed_("CellChecked",
                         Sexp::makeList({number(editRow_), number(editColumn_),
                                         Sexp::makeBool(cell->checked)}));
            }
            endEditing(false);
            return;
        case 4: case 5: case 34: case 35:
            openButton(style);
            return;
        case 6: case 7: case 8: case 9: case 10: case 11: case 12: case 14:
        case 17: case 42: {
            auto* line = new QLineEdit(viewport());
            line->setFrame(false);
            if (style == 12) line->setEchoMode(QLineEdit::Password);
            line->setText(cell->text);
            if (filters.contains(style)) {
                line->setValidator(makeFilter(filters.value(style), line));
            }
            placeEditor(line);
            line->selectAll();
            return;
        }
        case 13: {
            auto* lines = new QPlainTextEdit(viewport());
            lines->setFrameShape(QFrame::NoFrame);
            lines->document()->setDocumentMargin(1);
            lines->setTabChangesFocus(true);
            lines->setPlainText(QString(cell->text).replace("\r\n", "\n"));
            placeEditor(lines);
            lines->selectAll();
            return;
        }
        case 15: case 16: {
            QLocale locale;
            auto* edit = new QDateTimeEdit(viewport());
            edit->setFrame(false);
            edit->setDateTime(QDateTime::currentDateTime());
            if (style == 15) {
                edit->setDisplayFormat(locale.dateFormat(QLocale::ShortFormat));
                edit->setCalendarPopup(true);
                QDate date = locale.toDate(cell->text, QLocale::ShortFormat);
                if (!date.isValid()) {
                    date = QDate::fromString(cell->text, Qt::ISODate);
                }
                if (date.isValid()) edit->setDate(date);
            } else {
                edit->setDisplayFormat(locale.timeFormat(QLocale::LongFormat)
                                           .remove('t').trimmed());
                QTime time = QTime::fromString(cell->text, edit->displayFormat());
                if (!time.isValid()) {
                    time = QTime::fromString(cell->text, Qt::ISODate);
                }
                if (time.isValid()) edit->setTime(time);
            }
            placeEditor(edit);
            return;
        }
        case 30: case 31:
            chooseCellColor(style == 31);
            return;
        default: break;
    }
    if (!((style >= 18 && style <= 29) || style == 32 || style == 33 ||
          (style >= 36 && style <= 41) || style == 43)) {
        // nothing to edit it with
        endEditing(false);
        return;
    }
    unsigned edition = edition_;
    QPointer<Grid> self(this);
    askItems_(editRow_, editColumn_, [self, edition, style](const Sexp& items) {
        if (self && self->editing_ && self->edition_ == edition) {
            self->openCombo(style, items);
        }
    });
}

void Grid::openCombo(int style, const Sexp& items) {
    static const QHash<int, int> filters = {
        {37, 1}, {38, 2}, {39, 3}, {40, 5}, {41, 6}, {43, 4}};
    const GridCell* cell = cells->at(editRow_, editColumn_);
    if (!cell) {
        endEditing(false);
        return;
    }
    QStringList texts;
    QList<long long> values;
    QVector<ComboBox::ImagePlace> places;
    QList<std::optional<ComboBox::Layer>> layers;
    for (const Sexp& item : itemsOf(items)) {
        const SexpList& parts = item.asList();
        texts.append(decodeText(parts.at(0)));
        values.append(parts.at(1).asInt());
        int image = static_cast<int>(values.last());
        places.append({image, image, 0});
        layers.append(parts.size() > 2 ? decodeLayer(parts[2], palette())
                                       : std::nullopt);
    }
    auto* combo = new ComboBox(viewport());
    bool typed = style >= 36;
    combo->setInsertPolicy(QComboBox::NoInsert);
    combo->setEditable(typed);
    combo->setItems(texts);
    if (style == 20) combo->showColors(values);
    else if (style == 32) combo->showLineweights(values);
    else if (style == 27) combo->showLayers(layers);
    else if (style == 29) combo->showImages(images_, places);
    combo->setCurrentIndex(static_cast<int>(texts.indexOf(cell->text)));
    if (typed) {
        combo->setCompleter(nullptr);
        combo->setEditText(cell->text);
        if (filters.contains(style)) {
            combo->setValidator(makeFilter(filters.value(style), combo));
        }
    }
    int cellWidth = columnWidth(editColumn_);
    combo->view()->setMinimumWidth(
        qBound(cellWidth, combo->view()->sizeHintForColumn(0) + 20,
               3 * cellWidth));
    placeEditor(combo);
    if (typed) {
        combo->lineEdit()->selectAll();
        return;
    }
    // Choosing ends it, and so does closing the list.
    unsigned edition = edition_;
    QPointer<Grid> self(this);
    auto end = [self, edition]() {
        if (self && self->editing_ && self->edition_ == edition) {
            self->endEditing(true);
        }
    };
    connect(combo, &QComboBox::activated, this, end);
    combo->closed = [this, end]() { QTimer::singleShot(0, this, end); };
    combo->showPopup();
}

void Grid::openButton(int style) {
    auto* button = new QToolButton(viewport());
    if (style == 4) button->setText("...");
    else button->setIcon(this->style()->standardIcon(
        style == 5 ? QStyle::SP_ArrowUp : QStyle::SP_DirOpenIcon));
    connect(button, &QToolButton::clicked, this, [this, style]() {
        if (style < 34) {
            event_("ButtonClicked", {number(editRow_), number(editColumn_)});
            return;
        }
        if (choosing_) return;
        choosing_ = true;
        if (style == 34) {
            chooseFile(true, Sexp::makeNil());
            return;
        }
        unsigned edition = edition_;
        QPointer<Grid> self(this);
        askItems_(editRow_, editColumn_, [self, edition](const Sexp& items) {
            if (self && self->editing_ && self->edition_ == edition) {
                self->chooseFile(false, items);
            }
        });
    });
    placeEditor(button, true);
}

// ITEMS is what the cell lets choose from: the extensions, "dwg;dxf", then the
// title of the dialog.
void Grid::chooseFile(bool folder, const Sexp& items) {
    QStringList texts;
    for (const Sexp& item : itemsOf(items)) {
        texts.append(decodeText(item.asList().at(0)));
    }
    auto* dialog = new QFileDialog(this);
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setFileMode(folder ? QFileDialog::Directory
                               : QFileDialog::ExistingFile);
    dialog->setOption(QFileDialog::ShowDirsOnly, folder);
    if (!folder) {
        QStringList patterns;
        for (const QString& extension :
             texts.value(0, "dwg;dxf").split(';', Qt::SkipEmptyParts)) {
            patterns.append("*." + extension.trimmed());
        }
        dialog->setNameFilters({patterns.join(' '), "*"});
        if (!texts.value(1).isEmpty()) dialog->setWindowTitle(texts[1]);
    }
    const GridCell* cell = cells->at(editRow_, editColumn_);
    if (cell && !cell->text.isEmpty()) {
        QFileInfo now(QDir::fromNativeSeparators(cell->text));
        if (folder && now.isDir()) dialog->setDirectory(now.filePath());
        else if (!folder && now.dir().exists()) {
            dialog->setDirectory(now.dir());
            dialog->selectFile(now.fileName());
        }
    }
    unsigned edition = edition_;
    connect(dialog, &QFileDialog::finished, this,
            [this, dialog, edition](int result) {
        if (!editing_ || edition_ != edition) return;
        window()->activateWindow();
        if (result == QDialog::Accepted && !dialog->selectedFiles().isEmpty()) {
            keepText(QDir::toNativeSeparators(dialog->selectedFiles().first()));
        }
        endEditing(false);
    });
    dialog->open();
}

// The cell gets the name of the colour, and its number as image; -1 for a true one.
void Grid::chooseCellColor(bool trueColors) {
    const GridCell* cell = cells->at(editRow_, editColumn_);
    CadColor now;
    if (trueColors && cell->image == -1) {
        // the text is red, green and blue
        if (const auto color = colorNamed(cell->text, true)) now = *color;
    } else {
        now.index = cell->image < 0 ? cell->text.toInt() : cell->image;
        if (now.index < 0 || now.index > 256) now.index = trueColors ? 7 : 256;
    }
    choosing_ = true;
    const unsigned edition = edition_;
    chooseColor(this, now, trueColors,
                [this, edition](std::optional<CadColor> color) {
        if (!editing_ || edition_ != edition) return;
        window()->activateWindow();
        GridCell* cell = cells->at(editRow_, editColumn_);
        if (color && cell) {
            cell->text = nameOf(*color);
            cell->image = color->index;
            cells->changed(editRow_, editColumn_);
            changed_("CellColor",
                     Sexp::makeList({number(editRow_), number(editColumn_),
                                     Sexp::makeString(cell->text.toStdString()),
                                     number(cell->image)}));
        }
        endEditing(false);
        setFocus();
    });
}

// What happens to the editor.
bool Grid::eventFilter(QObject* object, QEvent* event) {
    if (object != editor_) return QTableView::eventFilter(object, event);
    if (event->type() == QEvent::FocusOut) {
        // its list, its calendar or a dialog takes the focus and gives it back
        auto reason = static_cast<QFocusEvent*>(event)->reason();
        QWidget* now = QApplication::focusWidget();
        if (reason != Qt::PopupFocusReason && !choosing_ &&
            !(now && editor_->isAncestorOf(now))) {
            unsigned edition = edition_;
            QTimer::singleShot(0, this, [this, edition]() {
                if (editing_ && edition_ == edition && editor_ &&
                    !editor_->hasFocus() &&
                    !QApplication::activePopupWidget()) {
                    endEditing(true);
                }
            });
        }
        return false;
    }
    if (event->type() != QEvent::KeyPress) return false;
    int key = static_cast<QKeyEvent*>(event)->key();
    if (key == Qt::Key_Escape) {
        endEditing(false);
        return true;
    }
    if (key == Qt::Key_Return || key == Qt::Key_Enter) {
        if (qobject_cast<QPlainTextEdit*>(object)) return false;
        if (auto* button = qobject_cast<QToolButton*>(object)) button->click();
        else endEditing(true);
        return true;
    }
    if (key == Qt::Key_Tab || key == Qt::Key_Backtab) {
        endEditing(true);
        focusNextPrevChild(key == Qt::Key_Tab);
        return true;
    }
    return false;
}

// ---- Grid: the user ---------------------------------------------------------

SexpList Grid::mousePlace(QMouseEvent* event) const {
    QPoint at = placeOf(viewport(), event->position().toPoint());
    return {flagsOf(event->buttons(), event->modifiers()), number(at.x()),
            number(at.y())};
}

void Grid::mousePressEvent(QMouseEvent* event) {
    int button = buttonNumber(event->button());
    if (!button) return;
    SexpList place = mousePlace(event);
    place.insert(place.begin(), number(button));
    event_("MouseDown", place);
    if (event->button() != Qt::LeftButton) return;
    QModelIndex cell = indexAt(event->position().toPoint());
    pressed_ = cell.isValid();
    if (!pressed_) {
        endEditing(true);
        return;
    }
    if (cell.row() != row_ || cell.column() != column_) {
        goTo(cell.row(), cell.column());
    }
    startEditing();
}

void Grid::mouseReleaseEvent(QMouseEvent* event) {
    int button = buttonNumber(event->button());
    if (!button) return;
    SexpList place = mousePlace(event);
    place.insert(place.begin(), number(button));
    event_("MouseUp", place);
    if (event->button() == Qt::LeftButton && std::exchange(pressed_, false)) {
        event_("Clicked", {number(row_), number(column_)});
    }
}

void Grid::mouseDoubleClickEvent(QMouseEvent* event) {
    if (event->button() == Qt::LeftButton && row_ >= 0) {
        event_("DblClicked", {number(row_), number(column_)});
    }
}

void Grid::mouseMoveEvent(QMouseEvent* event) {
    event_("MouseMove", mousePlace(event));
}

void Grid::keyPressEvent(QKeyEvent* event) {
    int key = event->key();
    bool forForm = key == Qt::Key_Return || key == Qt::Key_Enter ||
                   key == Qt::Key_Escape;
    // As in Windows, these come here only when the program waits for keys.
    if (forForm && !wantsAllKeys_()) {
        event->ignore();
        return;
    }
    // A handler replaces what the key does.
    if (key_(*event) || forForm) return;
    switch (key) {
        case Qt::Key_Space:
            startEditing();
            return;
        case Qt::Key_Up:
            if (row_ > 0) goTo(row_ - 1, column_);
            return;
        case Qt::Key_Down:
            if (row_ + 1 < cells->rowCount()) goTo(row_ + 1, column_);
            return;
        case Qt::Key_Left:
            if (column_ > (rowHeader_ ? 1 : 0)) goTo(row_, column_ - 1);
            return;
        case Qt::Key_Right:
            // from a whole row, to its first cell, but not to its header
            if (column_ + 1 < cells->columnCount() && row_ >= 0) {
                goTo(row_, qMax(rowHeader_ ? 1 : 0, column_ + 1));
            }
            return;
        case Qt::Key_PageUp:
            verticalScrollBar()->triggerAction(QScrollBar::SliderPageStepSub);
            return;
        case Qt::Key_PageDown:
            verticalScrollBar()->triggerAction(QScrollBar::SliderPageStepAdd);
            return;
        default: event->ignore();
    }
}

void Grid::keyReleaseEvent(QKeyEvent* event) {
    if (!key_(*event)) event->ignore();
}

// Between the grid and its editor, the focus goes nowhere for the program.
void Grid::focusChanged() {
    QWidget* now = QApplication::focusWidget();
    bool inside = now && (now == this || isAncestorOf(now));
    if (inside == inside_) return;
    inside_ = inside;
    event_(inside ? "SetFocus" : "KillFocus", {});
}

void Grid::focusInEvent(QFocusEvent* event) {
    // Not that of Qt, which makes the first cell its current one.
    QAbstractScrollArea::focusInEvent(event);
    focusChanged();
}

void Grid::focusOutEvent(QFocusEvent* event) {
    QAbstractScrollArea::focusOutEvent(event);
    if (event->reason() != Qt::PopupFocusReason) focusChanged();
}

void Grid::resizeEvent(QResizeEvent* event) {
    endEditing(true);
    QTableView::resizeEvent(event);
}

void Grid::showEvent(QShowEvent* event) {
    QTableView::showEvent(event);
    if (std::exchange(editWhenShown_, false)) {
        QTimer::singleShot(0, this, [this]() { startEditing(); });
    }
}

bool Grid::focusNextPrevChild(bool next) {
    return QAbstractScrollArea::focusNextPrevChild(next);
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::makeGrid(Control& control) {
    Control* self = &control;
    auto* grid = new Grid(this);
    control.widget = grid;
    grid->setImages(control.spec.images);
    grid->event_ = [this, self](const QString& name, SexpList arguments) {
        return handled(*self, name, std::move(arguments));
    };
    grid->changed_ = [this, self](const QString& name, const Sexp& value) {
        reporter_.changed(fid_, self->spec.id, name, value);
    };
    grid->ask_ = [this, self](const QString& event, SexpList arguments,
                              std::function<void(const Sexp&)> then) {
        askFirst(*self, event, std::move(arguments), std::move(then));
    };
    grid->askItems_ = [this, self](int row, int column,
                                   std::function<void(const Sexp&)> then) {
        reporter_.askItems(fid_, self->spec.id, row, column, std::move(then));
    };
    grid->key_ = [this, self](const QKeyEvent& what) {
        return keyHandled(*self, what);
    };
    grid->wantsAllKeys_ = [self]() {
        return !self->spec.eventName("KeyDown").isEmpty() ||
               !self->spec.eventName("KeyUp").isEmpty() ||
               !self->spec.eventName("ReturnPressed").isEmpty();
    };
    if (!control.spec.eventName("MouseMove").isEmpty()) {
        grid->viewport()->setMouseTracking(true);
    }
}

void FormPane::applyGrid(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* grid = static_cast<Grid*>(control.widget);
    // a copy: SPEC can change while it is used
    const Sexp value = spec.properties.value(key).value;
    if (key == "rows") {
        grid->setRows(itemsOf(value));
    } else if (key == "columns") {
        if (grid->setColumns(itemsOf(value))) {
            SexpList widths;
            for (int width : grid->widths()) widths.push_back(number(width));
            reporter_.changed(fid_, spec.id, "ColumnWidths",
                              Sexp::makeList(std::move(widths)));
        }
    } else if (key == "cells") {
        for (const Sexp& place : itemsOf(value)) {
            const SexpList& parts = place.asList();
            grid->setCell(static_cast<int>(parts.at(0).asInt()),
                          static_cast<int>(parts.at(1).asInt()), parts.at(2));
        }
    } else if (key == "currentcell") {
        const SexpList& parts = value.asList();
        grid->setCurrent(static_cast<int>(parts.at(0).asInt()),
                         static_cast<int>(parts.at(1).asInt()));
    } else if (key == "columnheader") {
        grid->horizontalHeader()->setVisible(spec.flag("ColumnHeader"));
    } else if (key == "rowheader") {
        grid->setRowHeader(spec.flag("RowHeader"));
    } else if (key == "rowheight") {
        grid->setRowHeight(static_cast<int>(
            qBound(0LL, spec.integer("RowHeight"), 1000LL)));
    } else if (key == "gridlines") {
        grid->setGridLines(spec.flag("GridLines"));
    } else if (key == "alternatingcolor" || key == "altorientation") {
        grid->setAlternate(spec.has("AlternatingColor")
                               ? spec.color("AlternatingColor", palette())
                               : QColor(),
                           spec.integer("AltOrientation") != 0);
    }
}

Sexp FormPane::callGrid(Control& control, const QString& name,
                        const SexpList& arguments) {
    auto* grid = static_cast<Grid*>(control.widget);
    auto argument = [&arguments](size_t i) {
        return static_cast<int>(arguments.at(i).asInt());
    };
    if (name == "getcolumnwidth") {
        return number(grid->widths().value(argument(0), 0));
    }
    if (name == "calccolumnwidth") {
        return number(grid->fontMetrics().horizontalAdvance(
            decodeText(arguments.at(0))));
    }
    if (name == "hitpointtest") {
        QModelIndex cell = grid->cellAt(QPoint(argument(0), argument(1)));
        return Sexp::makeList({number(cell.row()), number(cell.column())});
    }
    if (name == "startcelledit") {
        grid->startEditing();
        return Sexp::makeBool(true);
    }
    if (name == "cancelcelledit") {
        return Sexp::makeBool(grid->endEditing(true));
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
