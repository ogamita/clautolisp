#include "opendcl_tree.hpp"
#include "opendcl_form.hpp"

#include <QApplication>
#include <QHeaderView>
#include <QKeyEvent>
#include <QLineEdit>
#include <QMouseEvent>
#include <QPainter>
#include <QScrollBar>
#include <QStyledItemDelegate>
#include <QTimer>

#include <stdexcept>
#include <string>
#include <utility>

namespace clautolisp {

namespace {

Sexp number(long long value) { return Sexp::makeInt(value); }

class TreeDelegate : public QStyledItemDelegate {
public:
    explicit TreeDelegate(Tree* tree) : QStyledItemDelegate(tree), tree_(tree) {}

    void paint(QPainter* painter, const QStyleOptionViewItem& option,
               const QModelIndex& index) const override {
        QStyleOptionViewItem shown(option);
        // As in Windows, only the label looks selected, not the whole row.
        shown.rect.setWidth(qMin(option.rect.width(),
                                 sizeHint(option, index).width()));
        if (!tree_->showsSelection()) shown.state &= ~QStyle::State_Selected;
        shown.state &= ~QStyle::State_MouseOver;
        QStyledItemDelegate::paint(painter, shown, index);
    }

protected:
    void initStyleOption(QStyleOptionViewItem* option,
                         const QModelIndex& index) const override {
        QStyledItemDelegate::initStyleOption(option, index);
        if (!tree_->hasImages()) return;
        auto* item = static_cast<const TreeItem*>(tree_->itemFromIndex(index));
        if (!item) return;
        // An item without an image keeps the place of one.
        QPixmap image = tree_->pixmapOf(*item);
        option->features |= QStyleOptionViewItem::HasDecoration;
        option->icon = QIcon();
        for (auto mode : {QIcon::Normal, QIcon::Selected}) {
            option->icon.addPixmap(image, mode);    // the same, not tinted
        }
        option->decorationSize = tree_->iconSize();
    }

private:
    Tree* tree_;
};

} // namespace

// ---- Tree: the program ------------------------------------------------------

Tree::Tree(QWidget* parent) : QTreeWidget(parent), editTimer_(new QTimer(this)) {
    setColumnCount(1);
    setHeaderHidden(true);
    header()->setStretchLastSection(false);
    header()->setMinimumSectionSize(0);
    header()->setSectionResizeMode(QHeaderView::ResizeToContents);
    setItemDelegate(new TreeDelegate(this));
    setSelectionMode(SingleSelection);
    setEditTriggers(NoEditTriggers);
    setExpandsOnDoubleClick(false);
    setUniformRowHeights(true);
    setVerticalScrollMode(ScrollPerItem);
    setHorizontalScrollMode(ScrollPerPixel);
    editTimer_->setSingleShot(true);
    connect(editTimer_, &QTimer::timeout, this, [this]() {
        startEditing(static_cast<TreeItem*>(currentItem()));
    });
    connect(this, &QTreeWidget::currentItemChanged, this,
            [this](QTreeWidgetItem* now, QTreeWidgetItem*) {
        editTimer_->stop();
        if (quiet_) return;
        auto* item = static_cast<TreeItem*>(now);
        changed_("SelectedItem", number(item ? item->id : 0));
        if (item) event_("SelChanged", {number(item->id)});
    });
}

void Tree::setImages(const QVector<QImage>& images) {
    images_.clear();
    for (const QImage& image : images) images_.append(QPixmap::fromImage(image));
    if (!images.isEmpty()) setIconSize(images.first().size());
}

QPixmap Tree::pixmapOf(const TreeItem& item) const {
    int image = item.isExpanded() ? item.openImage : item.image;
    if (&item == currentItem() && item.selectedImage >= 0) {
        image = item.selectedImage;
    }
    if (image >= 0 && image < images_.size()) return images_[image];
    QPixmap nothing(iconSize());
    nothing.fill(Qt::transparent);
    return nothing;
}

void Tree::setBranches(bool lines, bool buttons, bool atRoot) {
    lines_ = lines;
    buttons_ = buttons;
    setRootIsDecorated(atRoot && (lines || buttons));
    viewport()->update();
}

void Tree::setShowSelectAlways(bool show) {
    showSelectAlways_ = show;
    viewport()->update();
}

void Tree::forget(QTreeWidgetItem* item) {
    for (int i = 0; i < item->childCount(); ++i) forget(item->child(i));
    long long id = static_cast<TreeItem*>(item)->id;
    if (editor_ && edited_ == id) {
        editor_->removeEventFilter(this);
        editor_->deleteLater();
        editor_ = nullptr;
    }
    if (scrollTo_ == id) scrollTo_ = 0;
    waiting_.remove(id);
    items_.remove(id);
}

void Tree::scrollItem(TreeItem* item, bool top) {
    if (!isVisible()) {                 // it has no size yet
        scrollTo_ = item->id;
        scrollToTop_ = top;
        return;
    }
    int across = horizontalScrollBar()->value();
    scrollToItem(item, top ? PositionAtTop : EnsureVisible);
    if (top) horizontalScrollBar()->setValue(across);
}

void Tree::applyChange(const SexpList& change) {
    const std::string& what = change.at(0).asKeyword();
    auto integer = [&change](size_t i) {
        return static_cast<int>(change.at(i).asInt());
    };
    if (what == "CLEAR") {
        for (int i = 0; i < topLevelItemCount(); ++i) forget(topLevelItem(i));
        clear();
        return;
    }
    if (what == "ADD") {
        QTreeWidgetItem* parent = itemNumber(change.at(2).asInt());
        if (!parent) {
            if (change.at(2).asInt() != 0) return;
            parent = invisibleRootItem();
        }
        auto* item = new TreeItem(change.at(1).asInt());
        item->setFlags(Qt::ItemIsEnabled | Qt::ItemIsSelectable);
        item->setText(0, decodeText(change.at(4)));
        item->image = integer(5);
        item->selectedImage = integer(6);
        item->openImage = integer(7);
        items_.insert(item->id, item);
        TreeItem* before = itemNumber(change.at(3).asInt());
        int place = before ? parent->indexOfChild(before) : -1;
        if (place < 0) parent->addChild(item);
        else parent->insertChild(place, item);
        return;
    }
    if (what == "SELECT") {
        TreeItem* item = itemNumber(change.at(1).asInt());
        setCurrentItem(item);
        if (item) scrollItem(item, false);
        else clearSelection();
        return;
    }
    TreeItem* item = itemNumber(change.at(1).asInt());
    if (!item) return;
    if (what == "REMOVE") {
        QTreeWidgetItem* parent = item->parent();
        forget(item);
        delete item;
        if (parent && !parent->childCount()) parent->setExpanded(false);
    } else if (what == "LABEL") {
        item->setText(0, decodeText(change.at(2)));
    } else if (what == "IMAGES") {
        item->image = integer(2);
        item->selectedImage = integer(3);
        item->openImage = integer(4);
        viewport()->update();
    } else if (what == "OPEN") {
        item->setExpanded(isTrue(change.at(2)));
    } else if (what == "ORDER") {
        int rank = 0;
        for (const Sexp& id : change.at(2).asList()) {
            if (TreeItem* child = itemNumber(id.asInt())) child->rank = rank++;
        }
        item->sortChildren(0, Qt::AscendingOrder);
    } else if (what == "SHOW" || what == "TOP") {
        scrollItem(item, what == "TOP");
    } else {
        throw std::invalid_argument("no such change");
    }
}

void Tree::applyChanges(const SexpList& changes) {
    bool wasQuiet = std::exchange(quiet_, true);
    setUpdatesEnabled(false);
    for (const Sexp& change : changes) applyChange(change.asList());
    setUpdatesEnabled(true);
    quiet_ = wasQuiet;
    placeEditor();
}

// ---- Tree: where things are -------------------------------------------------

TreeItem* Tree::itemWithText(const QString& text) const {
    for (TreeItem* item : items_) {
        if (item->text(0) == text) return item;
    }
    return nullptr;
}

TreeItem* Tree::rowAt(QPoint at) const {
    return static_cast<TreeItem*>(itemAt(QPoint(0, at.y())));
}

TreeItem* Tree::firstVisible() const {
    QTreeWidgetItem* item = isVisible() ? itemAt(QPoint(0, 1)) : nullptr;
    return static_cast<TreeItem*>(item ? item : topLevelItem(0));
}

int Tree::visibleCount() const {
    int height = sizeHintForRow(0);
    if (height <= 0) height = fontMetrics().height();
    return viewport()->height() / height;
}

QRect Tree::labelRect(const QTreeWidgetItem* item) const {
    QRect rect = visualItemRect(item);
    if (!rect.isValid()) return rect;
    QStyleOptionViewItem option;
    initViewItemOption(&option);
    QSize size = itemDelegate()->sizeHint(option, indexFromItem(item));
    rect.setWidth(qMin(rect.width(), size.width()));
    return rect;
}

QRect Tree::buttonRect(const QTreeWidgetItem* item) const {
    if (!buttons_ || !item->childCount() ||
        (!item->parent() && !rootIsDecorated())) {
        return QRect();
    }
    QRect rect = visualItemRect(item);
    return QRect(rect.left() - indentation(), rect.top(), indentation(),
                 rect.height());
}

void Tree::drawBranches(QPainter* painter, const QRect& rect,
                        const QModelIndex& index) const {
    const QTreeWidgetItem* item = itemFromIndex(index);
    if (!item) return;
    auto last = [](const QTreeWidgetItem* one, const QTreeWidget* tree) {
        const QTreeWidgetItem* parent = one->parent();
        return parent ? parent->child(parent->childCount() - 1) == one
                      : tree->topLevelItem(tree->topLevelItemCount() - 1) == one;
    };
    // Qt has put the colour of the selection there
    painter->fillRect(rect, palette().brush(QPalette::Base));
    painter->save();
    painter->setPen(QPen(palette().color(QPalette::Mid), 1, Qt::DotLine));
    int step = indentation();
    int x = rect.right() + 1 - step / 2 - 1;
    int y = rect.center().y();
    bool root = !item->parent();
    if (lines_ && (!root || rootIsDecorated())) {
        bool first = root && indexOfTopLevelItem(
            const_cast<QTreeWidgetItem*>(item)) == 0;
        painter->drawLine(x, first ? y : rect.top(), x,
                          last(item, this) ? y : rect.bottom());
        painter->drawLine(x, y, rect.right(), y);
        int column = x;
        for (const QTreeWidgetItem* above = item->parent(); above;
             above = above->parent()) {
            column -= step;
            if (!above->parent() && !rootIsDecorated()) break;
            if (!last(above, this)) {
                painter->drawLine(column, rect.top(), column, rect.bottom());
            }
        }
    }
    if (buttonRect(item).isValid()) {
        QRect box(x - 4, y - 4, 8, 8);
        painter->setPen(palette().color(QPalette::Dark));
        painter->setBrush(palette().color(QPalette::Base));
        painter->drawRect(box);
        painter->setPen(palette().color(QPalette::Text));
        painter->drawLine(x - 2, y, x + 2, y);
        if (!item->isExpanded()) painter->drawLine(x, y - 2, x, y + 2);
    }
    painter->restore();
}

// ---- Tree: the user ---------------------------------------------------------

void Tree::open(TreeItem* item, bool opened) {
    if (!item || !item->childCount() || item->isExpanded() == opened ||
        waiting_.contains(item->id)) {
        return;
    }
    // The program can fill the item then.
    long long id = item->id;
    waiting_.insert(id);
    QPointer<Tree> self(this);
    ask_("ItemExpanding", {number(id)}, [self, id, opened](const Sexp&) {
        if (!self) return;
        TreeItem* now = self->itemNumber(id);
        if (!self->waiting_.remove(id) || !now || !now->childCount() ||
            now->isExpanded() == opened) {
            return;
        }
        self->endEditing(true);
        now->setExpanded(opened);
        self->changed_("ItemOpen", Sexp::makeList({number(id),
                                                   Sexp::makeBool(opened)}));
        if (!opened) {
            for (QTreeWidgetItem* above = self->currentItem(); above;
                 above = above->parent()) {
                if (above == now) {
                    self->setCurrentItem(now);
                    break;
                }
            }
        }
        self->event_("ItemExpanded", {number(id)});
    });
}

void Tree::selectByMouse(TreeItem* item) {
    auto* before = static_cast<TreeItem*>(currentItem());
    if (item == before) {
        if (singleExpand_) open(item, !item->isExpanded());
        return;
    }
    setCurrentItem(item);
    if (!singleExpand_) return;
    // what was open for the one before closes
    TreeItem* closing = nullptr;
    for (QTreeWidgetItem* above = before; above; above = above->parent()) {
        bool common = false;
        for (QTreeWidgetItem* mine = item; mine; mine = mine->parent()) {
            if (mine == above) common = true;
        }
        if (common) break;
        closing = static_cast<TreeItem*>(above);
    }
    if (closing) open(closing, false);
    open(item, true);
}

void Tree::mousePressEvent(QMouseEvent* event) {
    endEditing(true);
    editTimer_->stop();
    QPoint at = event->position().toPoint();
    TreeItem* row = rowAt(at);
    pressed_ = false;
    if (event->button() == Qt::RightButton) {
        pressed_ = true;
        setCurrentItem(row);
        if (!row) clearSelection();
    } else if (event->button() == Qt::LeftButton) {
        pressed_ = true;
        if (row && buttonRect(row).contains(at)) open(row, !row->isExpanded());
    }
}

void Tree::mouseReleaseEvent(QMouseEvent* event) {
    if (!std::exchange(pressed_, false)) return;
    if (event->button() == Qt::RightButton) {
        event_("RightClick", {});
        return;
    }
    if (event->button() != Qt::LeftButton) return;
    // As in Windows, what is selected changes after that.
    event_("Clicked", {});
    QPoint at = event->position().toPoint();
    TreeItem* row = rowAt(at);
    if (!row || !labelRect(row).contains(at)) return;
    if (row == currentItem() && editable_ && !singleExpand_) {
        editTimer_->start(QApplication::doubleClickInterval());
    }
    selectByMouse(row);
}

void Tree::mouseDoubleClickEvent(QMouseEvent* event) {
    editTimer_->stop();
    pressed_ = false;
    if (event->button() == Qt::RightButton) {
        event_("RightDblClick", {});
        return;
    }
    if (event->button() != Qt::LeftButton) return;
    event_("DblClicked", {});
    QPoint at = event->position().toPoint();
    TreeItem* row = rowAt(at);
    if (row && (labelRect(row).contains(at) || buttonRect(row).contains(at))) {
        open(row, !row->isExpanded());
    }
}

void Tree::mouseMoveEvent(QMouseEvent* event) {
    QPoint at = viewport()->mapTo(this, event->position().toPoint()) -
                contentsRect().topLeft();
    event_("MouseMove", {flagsOf(event->buttons(), event->modifiers()),
                         number(at.x()), number(at.y())});
}

void Tree::keyPressEvent(QKeyEvent* event) {
    int key = event->key();
    bool enter = key == Qt::Key_Return || key == Qt::Key_Enter;
    bool forForm = enter || key == Qt::Key_Escape;
    // As in Windows, these come here only when the program waits for keys.
    if (forForm && !wantsAllKeys_()) {
        event->ignore();
        return;
    }
    key_(*event);
    if (enter) event_("ReturnPressed", {});
    if (forForm) return;
    auto* item = static_cast<TreeItem*>(currentItem());
    switch (key) {
        case Qt::Key_Left:
            if (item && item->isExpanded()) open(item, false);
            else if (item && item->parent()) setCurrentItem(item->parent());
            return;
        case Qt::Key_Right:
            if (item && item->isExpanded()) setCurrentItem(item->child(0));
            else open(item, true);
            return;
        case Qt::Key_Plus:
            open(item, true);
            return;
        case Qt::Key_Minus:
            open(item, false);
            return;
        case Qt::Key_Backspace:
            if (item && item->parent()) setCurrentItem(item->parent());
            return;
        case Qt::Key_Asterisk:          // Qt would open all without a word
        case Qt::Key_Space:
            return;
        default: QTreeWidget::keyPressEvent(event);
    }
}

void Tree::keyReleaseEvent(QKeyEvent* event) {
    key_(*event);
}

void Tree::focusInEvent(QFocusEvent* event) {
    // Not that of QTreeWidget, which has its own idea of the current item.
    QAbstractScrollArea::focusInEvent(event);
    viewport()->update();
    if (event->reason() == Qt::PopupFocusReason) return;
    // As in Windows, something is always selected in a tree with the focus.
    if (!currentItem() && topLevelItemCount()) setCurrentItem(firstVisible());
    event_("SetFocus", {});
}

void Tree::focusOutEvent(QFocusEvent* event) {
    QAbstractScrollArea::focusOutEvent(event);
    editTimer_->stop();
    viewport()->update();
    if (event->reason() != Qt::PopupFocusReason) event_("KillFocus", {});
}

void Tree::resizeEvent(QResizeEvent* event) {
    endEditing(true);
    QTreeWidget::resizeEvent(event);
}

void Tree::scrollContentsBy(int dx, int dy) {
    QTreeWidget::scrollContentsBy(dx, dy);
    placeEditor();
}

void Tree::showEvent(QShowEvent* event) {
    QTreeWidget::showEvent(event);
    if (TreeItem* item = itemNumber(std::exchange(scrollTo_, 0))) {
        scrollItem(item, scrollToTop_);
    }
}

// ---- Tree: editing a label --------------------------------------------------

void Tree::placeEditor() {
    TreeItem* item = editor_ ? itemNumber(edited_) : nullptr;
    if (!item) return;
    QRect rect = labelRect(item);
    if (hasImages()) rect.setLeft(rect.left() + iconSize().width() + 4);
    int width = editor_->fontMetrics().horizontalAdvance(editor_->text()) + 30;
    rect.setWidth(qMax(20, qMin(width, viewport()->width() - rect.left())));
    editor_->setGeometry(rect);
}

bool Tree::startEditing(TreeItem* item) {
    if (!item || !editable_ || !isVisible()) return false;
    endEditing(true);
    scrollItem(item, false);
    event_("BeginLabelEdit", {number(item->id)});
    edited_ = item->id;
    editor_ = new QLineEdit(item->text(0), viewport());
    editor_->setFont(font());
    editor_->setTextMargins(0, 0, 0, 0);
    editor_->installEventFilter(this);
    connect(editor_, &QLineEdit::textChanged, this, [this]() { placeEditor(); });
    placeEditor();
    editor_->show();
    editor_->selectAll();
    editor_->setFocus();
    return true;
}

bool Tree::endEditing(bool keep) {
    if (!editor_) return false;
    QLineEdit* editor = editor_;
    editor_ = nullptr;
    editor->removeEventFilter(this);
    TreeItem* item = itemNumber(edited_);
    QString text = editor->text();
    // also when the window is not the active one
    bool hadFocus = window()->focusWidget() == editor;
    if (item) {
        if (!keep) text = item->text(0);
        Sexp label = Sexp::makeString(text.toStdString());
        if (text != item->text(0)) {
            item->setText(0, text);
            changed_("EditedLabel", Sexp::makeList({number(item->id), label}));
        }
        event_("EndLabelEdit", {label, number(item->id)});
    }
    editor->hide();
    editor->deleteLater();
    if (hadFocus) setFocus();
    return true;
}

bool Tree::eventFilter(QObject* object, QEvent* event) {
    if (!editor_ || object != editor_) {
        return QTreeWidget::eventFilter(object, event);
    }
    if (event->type() == QEvent::FocusOut) {
        if (static_cast<QFocusEvent*>(event)->reason() != Qt::PopupFocusReason) {
            QPointer<QLineEdit> editor(editor_);
            QTimer::singleShot(0, this, [this, editor]() {
                if (editor && editor == editor_ && !editor->hasFocus()) {
                    endEditing(true);
                }
            });
        }
        return false;
    }
    if (event->type() != QEvent::KeyPress) return false;
    int key = static_cast<QKeyEvent*>(event)->key();
    bool enter = key == Qt::Key_Return || key == Qt::Key_Enter;
    if (!enter && key != Qt::Key_Escape) return false;
    endEditing(enter);
    return true;
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::makeTree(Control& control) {
    Control* self = &control;
    auto* tree = new Tree(this);
    control.widget = tree;
    tree->setImages(control.spec.images);
    tree->event_ = [this, self](const QString& name, SexpList arguments) {
        userEvent(*self, name, std::move(arguments));
    };
    tree->changed_ = [this, self](const QString& name, const Sexp& value) {
        reporter_.changed(fid_, self->spec.id, name, value);
    };
    tree->ask_ = [this, self](const QString& event, SexpList arguments,
                              std::function<void(const Sexp&)> then) {
        askFirst(*self, event, std::move(arguments), std::move(then));
    };
    tree->key_ = [this, self](const QKeyEvent& what) { keyHandled(*self, what); };
    tree->wantsAllKeys_ = [self]() {
        return !self->spec.eventName("KeyDown").isEmpty() ||
               !self->spec.eventName("KeyUp").isEmpty() ||
               !self->spec.eventName("ReturnPressed").isEmpty();
    };
    if (!control.spec.eventName("MouseMove").isEmpty()) {
        tree->viewport()->setMouseTracking(true);
    }
}

void FormPane::applyTree(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* tree = static_cast<Tree*>(control.widget);
    if (key == "changes") {
        // It is not a state: nothing keeps it.
        const Sexp value = control.spec.properties.take(key).value;
        if (value.type() == Sexp::Type::List) tree->applyChanges(value.asList());
    } else if (key == "haslines" || key == "hasbuttons" || key == "linesatroot") {
        tree->setBranches(spec.flag("HasLines", true),
                          spec.flag("HasButtons", true),
                          spec.flag("LinesAtRoot", true));
    } else if (key == "indent") {
        tree->setIndentation(static_cast<int>(
            qBound(11LL, spec.integer("Indent", 17), 500LL)));
    } else if (key == "editlabels") {
        tree->setEditable(spec.flag("EditLabels"));
    } else if (key == "showselectalways") {
        tree->setShowSelectAlways(spec.flag("ShowSelectAlways"));
    } else if (key == "singleclickexpand") {
        tree->setSingleExpand(spec.flag("SingleClickExpand"));
    }
}

Sexp FormPane::callTree(Control& control, const QString& name,
                        const SexpList& arguments) {
    auto* tree = static_cast<Tree*>(control.widget);
    if (name == "getfirstvisibleitem") {
        TreeItem* item = tree->firstVisible();
        return item ? number(item->id) : Sexp::makeNil();
    }
    if (name == "getvisiblecount") return number(tree->visibleCount());
    if (name == "startlabeledit") {
        return Sexp::makeBool(tree->startEditing(
            tree->itemNumber(arguments.at(0).asInt())));
    }
    if (name == "cancellabeledit") return Sexp::makeBool(tree->endEditing(false));
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
