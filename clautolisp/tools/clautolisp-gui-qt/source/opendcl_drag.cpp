#include "opendcl_drag.hpp"
#include "opendcl_blocks.hpp"
#include "opendcl_lists.hpp"
#include "opendcl_table.hpp"
#include "opendcl_tree.hpp"
#include "opendcl_views.hpp"

#include <QAbstractButton>
#include <QApplication>
#include <QDir>
#include <QDropEvent>
#include <QLineEdit>
#include <QMimeData>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QRubberBand>
#include <QTextDocumentFragment>
#include <QUrl>

#include <algorithm>

namespace clautolisp {

std::function<Qt::DropAction(QDrag&, Qt::DropActions)> Dragging::perform;
std::shared_ptr<Dragging::Origin> Dragging::origin_;

namespace {

const char* const format = "application/x-clautolisp-opendcl-control";

bool isDrawingOrText(const QString& type) {
    return type == "LABEL" || type == "TEXT-BUTTON" || type == "GRAPHIC-BUTTON" ||
           type == "PICTURE-BOX" || type == "SLIDE-VIEW" || type == "HATCH" ||
           type == "DWG-PREVIEW" || type == "BLOCK-VIEW";
}
bool isList(const QString& type) {
    return type == "LIST-BOX" || type == "DWG-LIST";
}
bool isTable(const QString& type) {
    return type == "LIST-VIEW" || type == "BLOCK-LIST";
}
bool isDraggable(const QString& type) {
    return isDrawingOrText(type) || isList(type) || isTable(type) ||
           type == "TEXT-BOX" || type == "TREE";
}

// What OpenDCL gives to the controls of a project that does not say it.
bool allowsBegin(const Control& control) {
    const QString& type = control.spec.type;
    return control.spec.flag("DragnDropAllowBegin",
                             type == "BLOCK-LIST" || type == "DWG-LIST");
}
bool allowsDrop(const Control& control) {
    const QString& type = control.spec.type;
    return type != "BLOCK-LIST" && type != "DWG-LIST" &&
           control.spec.flag("DragnDropAllowDrop", type != "TEXT-BUTTON");
}

bool isUnder(const QTreeWidgetItem* item, const QTreeWidgetItem* other) {
    for (; item; item = item->parent()) {
        if (item == other) return true;
    }
    return false;
}

// The one of ACTIONS that is nearest to WANTED.
Qt::DropAction among(Qt::DropActions actions, Qt::DropAction wanted) {
    if (wanted == Qt::IgnoreAction || (actions & wanted)) return wanted;
    for (Qt::DropAction other : {Qt::CopyAction, Qt::MoveAction, Qt::LinkAction}) {
        if (actions & other) return other;
    }
    return Qt::IgnoreAction;
}

// What a handler has returned: 0, 1, 2 or 4, which are the actions of Qt too.
std::optional<Qt::DropAction> actionIn(const Sexp& answer) {
    if (answer.type() != Sexp::Type::Integer) return std::nullopt;
    switch (answer.asInt()) {
        case 0: return Qt::IgnoreAction;
        case 1: return Qt::CopyAction;
        case 2: return Qt::MoveAction;
        case 4: return Qt::LinkAction;
        default: return std::nullopt;
    }
}

// Where AT is in the text of the text box WIDGET; whether it is selected.
int positionIn(QWidget* widget, QPoint at) {
    if (auto* line = qobject_cast<QLineEdit*>(widget)) {
        return line->cursorPositionAt(at);
    }
    return static_cast<QPlainTextEdit*>(widget)->cursorForPosition(at).position();
}
std::pair<int, int> selectionOf(QWidget* widget) {
    if (auto* line = qobject_cast<QLineEdit*>(widget)) {
        return line->hasSelectedText()
            ? std::pair(line->selectionStart(), line->selectionEnd())
            : std::pair(0, 0);
    }
    const QTextCursor cursor = static_cast<QPlainTextEdit*>(widget)->textCursor();
    return {cursor.selectionStart(), cursor.selectionEnd()};
}
QString selectedTextOf(QWidget* widget) {
    if (auto* line = qobject_cast<QLineEdit*>(widget)) return line->selectedText();
    return static_cast<QPlainTextEdit*>(widget)->textCursor().selection().toPlainText();
}
void removeText(QWidget* widget, int first, int last) {
    if (last <= first) return;
    if (auto* line = qobject_cast<QLineEdit*>(widget)) {
        line->setSelection(first, last - first);
        line->del();
    } else {
        QTextCursor cursor = static_cast<QPlainTextEdit*>(widget)->textCursor();
        cursor.setPosition(first);
        cursor.setPosition(last, QTextCursor::KeepAnchor);
        cursor.removeSelectedText();
    }
}

} // namespace

Dragging::Dragging(FormPane* pane) : QObject(pane), pane_(pane) {}

void Dragging::watch(Control& control) {
    if (!isDraggable(control.spec.type)) return;
    QList<QWidget*> widgets;
    if (auto* list = dynamic_cast<ListView*>(control.widget)) {
        widgets = {list->table->viewport(), list->icons->viewport()};
    } else if (auto* area = qobject_cast<QAbstractScrollArea*>(control.widget)) {
        widgets = {area->viewport()};
        area->setAcceptDrops(false);    // or it would get what this one refuses
    } else {
        widgets = {control.widget};
    }
    for (QWidget* widget : widgets) {
        watched_.insert(widget, &control);
        widget->installEventFilter(this);
    }
    apply(control);
}

void Dragging::apply(Control& control) {
    for (auto it = watched_.cbegin(); it != watched_.cend(); ++it) {
        if (it.value() == &control) {
            static_cast<QWidget*>(it.key())->setAcceptDrops(allowsDrop(control));
        }
    }
}

bool Dragging::eventFilter(QObject* object, QEvent* event) {
    Control* control = watched_.value(object);
    if (!control || replaying_) return false;
    auto* widget = static_cast<QWidget*>(object);
    switch (event->type()) {
        case QEvent::MouseButtonPress:
            return press(*control, widget, event);
        case QEvent::MouseMove:
            return armed_ == control && move(object, event);
        case QEvent::MouseButtonRelease: {
            if (static_cast<QMouseEvent*>(event)->button() != Qt::LeftButton) {
                return false;
            }
            // Nothing was dragged: this is a click.
            bool withheld = armed_ == control && withheld_;
            armed_ = nullptr;
            asking_ = false;
            if (!withheld) return false;
            QMouseEvent down(QEvent::MouseButtonPress, QPointF(armedAt_),
                             widget->mapToGlobal(QPointF(armedAt_)),
                             Qt::LeftButton, Qt::LeftButton,
                             static_cast<QMouseEvent*>(event)->modifiers());
            QPointer<Dragging> self(this);
            QPointer<QWidget> target(widget);
            replaying_ = true;
            QApplication::sendEvent(widget, &down);
            if (!self) return true;
            replaying_ = false;
            return !target;
        }
        case QEvent::DragEnter:
            enter(*control, widget, *static_cast<QDropEvent*>(event));
            return true;
        case QEvent::DragMove:
            over(*control, widget, *static_cast<QDropEvent*>(event));
            return true;
        case QEvent::DragLeave:
            leave();
            return true;
        case QEvent::Drop:
            drop(*control, widget, *static_cast<QDropEvent*>(event));
            return true;
        default: return false;
    }
}

// ---- Dragging from a control ------------------------------------------------

bool Dragging::press(Control& control, QWidget* widget, QEvent* event) {
    auto* what = static_cast<QMouseEvent*>(event);
    armed_ = nullptr;
    asking_ = false;
    withheld_ = false;
    if (what->button() != Qt::LeftButton || !control.widget->isEnabled()) {
        return false;
    }
    const QPoint at = what->position().toPoint();
    const bool allowed = allowsBegin(control);
    const QString& type = control.spec.type;
    if (type == "TEXT-BOX") {
        auto [first, last] = selectionOf(control.widget);
        int position = positionIn(control.widget, at);
        if (first == last || position < first || position > last) return false;
        if (!allowed) {
            // Qt always lets one drag from a text of several lines
            if (auto* text = qobject_cast<QPlainTextEdit*>(control.widget)) {
                QTextCursor cursor = text->textCursor();
                cursor.clearSelection();
                text->setTextCursor(cursor);
            }
            return false;
        }
        withheld_ = true;
    } else if (!allowed) {
        return false;
    } else if (isList(type)) {
        auto* list = static_cast<ListBox*>(control.widget);
        QListWidgetItem* item = list->itemAt(at);
        if (!item) return false;
        // the press would take it out of what is selected
        withheld_ = item->isSelected() &&
                    list->selectionMode() == QAbstractItemView::MultiSelection;
    } else if (isTable(type)) {
        auto* list = static_cast<ListView*>(control.widget);
        if (!list->cellAt(list->placeOf(widget, at)).isValid()) return false;
    } else if (type == "TREE") {
        auto* tree = static_cast<Tree*>(control.widget);
        TreeItem* item = tree->rowAt(at);
        if (!item || !tree->labelRect(item).contains(at)) return false;
    }
    armed_ = &control;
    armedWidget_ = widget;
    armedAt_ = at;
    return withheld_;
}

bool Dragging::move(QObject* object, QEvent* event) {
    auto* what = static_cast<QMouseEvent*>(event);
    if (!(what->buttons() & Qt::LeftButton)) {
        armed_ = nullptr;
        return false;
    }
    if (asking_) return true;
    if ((what->position().toPoint() - armedAt_).manhattanLength() >=
        QApplication::startDragDistance()) {
        begin();
        return true;
    }
    // The lists would begin to select or to drag by themselves.
    if (!isList(armed_->spec.type) && !isTable(armed_->spec.type)) return withheld_;
    pane_->eventFilter(object, event);
    return true;
}

void Dragging::begin() {
    Control& control = *armed_;
    const QString& type = control.spec.type;
    auto origin = std::make_shared<Origin>();
    origin->from = this;
    origin->control = &control;
    QString text;
    Qt::DropActions actions = Qt::CopyAction | Qt::MoveAction;
    if (type == "TEXT-BOX") {
        text = selectedTextOf(control.widget);
        // The other control takes the focus, and this one its selection then.
        auto [first, last] = selectionOf(control.widget);
        origin->items = {first, last};
        if (control.spec.flag("ReadOnly")) actions = Qt::CopyAction;
    } else if (isList(type)) {
        auto* list = static_cast<ListBox*>(control.widget);
        QStringList lines;
        for (int row = 0; row < list->count(); ++row) {
            QListWidgetItem* item = list->item(row);
            if (!item->isSelected()) continue;
            origin->items.append(row);
            lines.append(type == "DWG-LIST"
                             ? QDir::toNativeSeparators(
                                   QDir(control.spec.text("Folder"))
                                       .filePath(item->text()))
                             : item->text());
        }
        text = lines.join('\n');
        if (origin->items.isEmpty()) {
            armed_ = nullptr;
            return;
        }
    } else if (isTable(type)) {
        auto* list = static_cast<ListView*>(control.widget);
        int row = list->cellAt(list->placeOf(armedWidget_, armedAt_)).row();
        origin->items.append(row);
        QStringList cells;
        for (int column = 0; column < list->model->columnCount(); ++column) {
            cells.append(list->model->index(row, column).data().toString());
        }
        while (cells.size() > 1 && cells.last().isEmpty()) cells.removeLast();
        text = cells.join('\t');
        if (type == "BLOCK-LIST") actions = Qt::CopyAction;
    } else if (type == "TREE") {
        TreeItem* item = static_cast<Tree*>(control.widget)->rowAt(armedAt_);
        if (!item) {
            armed_ = nullptr;
            return;
        }
        origin->items.append(item->id);
        text = item->text(0);
    } else {
        text = type == "BLOCK-VIEW" ? control.spec.text("BlockName")
             : type == "DWG-PREVIEW" ? control.spec.text("DwgName")
                                     : control.spec.text("Caption");
        actions = Qt::CopyAction;
    }
    asking_ = true;
    const int question = ++question_;
    QPointer<Dragging> self(this);
    pane_->askFirst(control, "DragnDropBegin", {},
                    [self, question, origin, text, actions](const Sexp& answer) {
        // the user may have let go of the button meanwhile
        if (!self || !self->asking_ || question != self->question_) return;
        Qt::DropActions allowed = actions;
        if (auto action = actionIn(answer)) allowed = *action;
        self->start(origin, text, allowed);
    });
}

void Dragging::start(const std::shared_ptr<Origin>& origin, const QString& text,
                     Qt::DropActions actions) {
    armed_ = nullptr;
    asking_ = false;
    if (actions == Qt::DropActions(Qt::IgnoreAction)) return;
    forgetPress(*origin->control);
    auto* data = new QMimeData;
    data->setData(format, QByteArray::number(pane_->fid()) + ' ' +
                              QByteArray::number(origin->control->spec.id));
    if (!text.isEmpty()) data->setText(text);
    // Not of the pane, which the program can close meanwhile.
    auto* drag = new QDrag(qApp);
    drag->setMimeData(data);
    QPointer<Dragging> self(this);
    origin_ = origin;
    Qt::DropAction done;
    if (auto user = std::exchange(perform, nullptr)) {
        done = user(*drag, actions);
        drag->deleteLater();
    } else {
        done = drag->exec(actions);     // Qt deletes it
    }
    origin_.reset();
    if (self && !origin->dropped && done == Qt::MoveAction) takeAway(*origin);
}

// The release of the button goes to where the user drops, not to CONTROL.
void Dragging::forgetPress(Control& control) {
    control.pressed = false;
    if (auto* button = qobject_cast<QAbstractButton*>(control.widget)) {
        button->setDown(false);
    } else if (auto* tree = dynamic_cast<Tree*>(control.widget)) {
        tree->forgetPress();
    } else if (auto* view = dynamic_cast<CadView*>(control.widget)) {
        view->clicks = 0;
        if (auto* block = dynamic_cast<BlockView*>(view)) {
            block->release(Qt::LeftButton);
        }
    }
}

// What was dragged has been moved elsewhere.
void Dragging::takeAway(const Origin& origin) {
    if (origin.items.isEmpty()) return;
    if (origin.control->spec.type == "TEXT-BOX") {
        removeText(origin.control->widget, static_cast<int>(origin.items[0]),
                   static_cast<int>(origin.items[1]));
        return;
    }
    SexpList items;
    for (long long item : origin.items) items.push_back(Sexp::makeInt(item));
    pane_->reporter_.event(pane_->fid(), origin.control->spec.id, "Taken",
                           {Sexp::makeList(std::move(items))});
}

// ---- Dropping on a control --------------------------------------------------

std::shared_ptr<Dragging::Origin> Dragging::originOf(const QMimeData& data) {
    return origin_ && origin_->from && data.hasFormat(format) ? origin_ : nullptr;
}

bool Dragging::isSame(const std::shared_ptr<Origin>& origin,
                      const Control& control) const {
    return origin && origin->from == this && origin->control == &control;
}

Dragging::Place Dragging::placeAt(Control& control, QWidget* widget,
                                  QPoint at) const {
    Place place;
    if (auto* tree = dynamic_cast<Tree*>(control.widget)) {
        TreeItem* item = tree->rowAt(at);
        place.item = item ? item->id : 0;
    } else if (auto* list = dynamic_cast<ListView*>(control.widget)) {
        place.point = list->placeOf(widget, at);
    } else if (isDrawingOrText(control.spec.type)) {
        place.point = at - widget->contentsRect().topLeft();
    } else {
        place.point = at;
    }
    return place;
}

int Dragging::insertionAt(Control& control, QWidget* widget, QPoint at) const {
    Q_UNUSED(widget);
    QAbstractItemView* view;
    if (auto* list = dynamic_cast<ListView*>(control.widget)) view = list->view();
    else view = static_cast<ListBox*>(control.widget);
    const int count = view->model()->rowCount();
    const QModelIndex row = view->indexAt(at);
    if (row.isValid()) {
        return row.row() + (at.y() > view->visualRect(row).center().y() ? 1 : 0);
    }
    if (count == 0 || !isTable(control.spec.type)) return count;
    // beside the rows or under them
    return at.y() >
                   view->visualRect(view->model()->index(count - 1, 0)).bottom()
               ? count : 0;
}

Sexp Dragging::toWire(const Control& control, const Place& place) const {
    if (control.spec.type == "TREE") return Sexp::makeInt(place.item);
    return Sexp::makeList({Sexp::makeInt(place.point.x()),
                           Sexp::makeInt(place.point.y())});
}

void Dragging::enter(Control& control, QWidget* widget, QDropEvent& event) {
    over_ = &control;
    asked_.reset();
    waiting_ = false;
    ++question_;
    answer_ = Qt::IgnoreAction;
    over(control, widget, event);
    // Refused here, Qt would say nothing of where the mouse goes next.
    if (control.widget->isEnabled() && allowsDrop(control)) event.accept();
}

void Dragging::over(Control& control, QWidget* widget, QDropEvent& event) {
    const QPoint at = event.position().toPoint();
    const bool copying = event.modifiers() & Qt::ControlModifier;
    effect_ = Qt::IgnoreAction;
    if (control.widget->isEnabled() && allowsDrop(control)) {
        auto origin = originOf(*event.mimeData());
        const Place place = placeAt(control, widget, at);
        effect_ = copying ? Qt::CopyAction : Qt::MoveAction;
        auto* tree = dynamic_cast<Tree*>(control.widget);
        if (tree) {
            TreeItem* item = tree->itemNumber(place.item);
            // An item can only be copied, not moved, on what is under itself.
            if (!item || (isSame(origin, control) && !copying &&
                          isUnder(item, tree->itemNumber(origin->items.first())))) {
                effect_ = Qt::IgnoreAction;
            }
        }
        if (origin && !control.spec.eventName("DragOverFromControl").isEmpty()) {
            if (!waiting_ && !(asked_ && *asked_ == place)) {
                asked_ = place;
                waiting_ = true;
                const int question = ++question_;
                const Qt::DropAction usual = tree ? effect_ : Qt::IgnoreAction;
                QPointer<Dragging> self(this);
                pane_->askFirst(
                    control, "DragOverFromControl",
                    {Sexp::makeInt(origin->from->pane_->fid()),
                     Sexp::makeInt(origin->control->spec.id),
                     toWire(control, place)},
                    [self, question, usual](const Sexp& answer) {
                        if (!self || question != self->question_) return;
                        self->waiting_ = false;
                        self->answer_ = actionIn(answer).value_or(usual);
                    });
            }
            effect_ = answer_;          // of the last place it knows
        }
        effect_ = among(event.possibleActions(), effect_);
    }
    event.setDropAction(effect_);
    if (effect_ == Qt::IgnoreAction) event.ignore();
    else event.accept();
    if (effect_ == Qt::IgnoreAction) {
        if (mark_) mark_->hide();
    } else {
        showMark(control, widget, at);
    }
}

void Dragging::leave() {
    over_ = nullptr;
    ++question_;
    waiting_ = false;
    if (mark_) mark_->hide();
}

void Dragging::showMark(Control& control, QWidget* widget, QPoint at) {
    QRect where;
    auto* tree = dynamic_cast<Tree*>(control.widget);
    if (tree) {
        if (TreeItem* item = tree->rowAt(at)) where = tree->labelRect(item);
    } else if (auto* list = dynamic_cast<ListBox*>(control.widget)) {
        const int row = insertionAt(control, widget, at);
        const int count = list->count();
        if (count) {
            where = list->visualItemRect(list->item(qMin(row, count - 1)));
            if (row == count) where.setTop(where.bottom() - 1);
            else where.setHeight(2);
        } else {
            where = QRect(0, 0, widget->width(), 2);
        }
    }
    if (where.isEmpty()) {
        if (mark_) mark_->hide();
        return;
    }
    if (mark_ && mark_->parentWidget() != widget) delete mark_;
    if (!mark_) {
        mark_ = new QRubberBand(tree ? QRubberBand::Rectangle : QRubberBand::Line,
                                widget);
    }
    mark_->setGeometry(where);
    mark_->show();
}

void Dragging::drop(Control& control, QWidget* widget, QDropEvent& event) {
    auto origin = originOf(*event.mimeData());
    const QPoint at = event.position().toPoint();
    const Qt::DropAction effect = among(event.possibleActions(), effect_);
    leave();
    event.setDropAction(effect);
    if (effect == Qt::IgnoreAction || !control.widget->isEnabled() ||
        !allowsDrop(control)) {
        event.ignore();
        return;
    }
    event.accept();
    if (origin) origin->dropped = true;
    const Place place = placeAt(control, widget, at);
    // What a file manager drags is no text in Windows. OpenDCL takes the first file.
    const QMimeData& data = *event.mimeData();
    QString text;
    if (data.hasUrls() && data.urls().first().isLocalFile()) {
        if (control.spec.type == "LIST-VIEW") {
            text = QDir::toNativeSeparators(data.urls().first().toLocalFile());
        }
    } else if (data.hasText()) {
        text = data.text();
    }
    auto finish = [origin](Qt::DropAction done) {
        if (origin && origin->from && done == Qt::MoveAction) {
            origin->from->takeAway(*origin);
        }
    };
    QPointer<Dragging> self(this);
    QPointer<QWidget> target(widget);
    Control* const to = &control;
    // Without a handler for the controls, that for the others is called.
    auto otherwise = [self, to, target, at, place, text, origin, effect, finish]() {
        if (!self || !target) return false;
        if (!to->spec.eventName("DragnDropFromOther").isEmpty()) {
            self->pane_->userEvent(*to, "DragnDropFromOther",
                                   {self->toWire(*to, place)});
            finish(effect);
            return true;
        }
        if (!self->put(*to, target, at, text, origin, effect)) return false;
        // within one control PUT has moved it
        if (!self->isSame(origin, *to)) finish(effect);
        return true;
    };
    if (!origin || control.spec.eventName("DragnDropFromControl").isEmpty()) {
        if (!otherwise()) {
            event.setDropAction(Qt::IgnoreAction);
            event.ignore();
        }
        return;
    }
    SexpList arguments{Sexp::makeInt(origin->from->pane_->fid()),
                       Sexp::makeInt(origin->control->spec.id),
                       toWire(control, place)};
    if (control.spec.type != "TREE") {
        pane_->userEvent(control, "DragnDropFromControl", std::move(arguments));
        finish(effect);
        return;
    }
    // That of a tree can say what was done, or with -1 that nothing was.
    pane_->askFirst(control, "DragnDropFromControl", std::move(arguments),
                    [otherwise, finish, effect](const Sexp& answer) {
        if (answer.type() == Sexp::Type::Integer && answer.asInt() == -1) {
            otherwise();
        } else {
            finish(actionIn(answer).value_or(effect));
        }
    });
}

bool Dragging::put(Control& control, QWidget* widget, QPoint at,
                   const QString& text, const std::shared_ptr<Origin>& origin,
                   Qt::DropAction effect) {
    const QString& type = control.spec.type;
    const bool same = isSame(origin, control);
    const bool move = same && effect == Qt::MoveAction;
    if (text.isEmpty()) return false;
    if (type == "TEXT-BOX") return putInText(control, at, text, move);
    if (type != "LIST-BOX" && type != "LIST-VIEW" && type != "TREE") return false;
    SexpList own;
    if (same) {
        for (long long item : origin->items) own.push_back(Sexp::makeInt(item));
    }
    const long long where = type == "TREE" ? placeAt(control, widget, at).item
                                           : insertionAt(control, widget, at);
    pane_->reporter_.event(
        pane_->fid(), control.spec.id, "Dropped",
        {Sexp::makeInt(where), Sexp::makeString(text.toStdString()),
         own.empty() ? Sexp::makeNil() : Sexp::makeList(std::move(own)),
         move ? Sexp::makeBool(true) : Sexp::makeNil()});
    return true;
}

bool Dragging::putInText(Control& control, QPoint at, const QString& text,
                         bool move) {
    auto* line = qobject_cast<QLineEdit*>(control.widget);
    auto* box = qobject_cast<QPlainTextEdit*>(control.widget);
    if (line ? line->isReadOnly() : !box || box->isReadOnly()) return false;
    int position = positionIn(control.widget, at);
    if (move) {
        auto [first, last] = selectionOf(control.widget);
        if (position >= first && position <= last) return true;
        removeText(control.widget, first, last);
        if (position > last) position -= last - first;
    }
    if (line) {
        line->setCursorPosition(position);  // selects nothing any more
        line->insert(QString(text).replace("\r\n", "\n"));
    } else {
        QTextCursor cursor = box->textCursor();
        cursor.setPosition(position);
        cursor.insertText(QString(text).replace("\r\n", "\n"));
        box->setTextCursor(cursor);
    }
    control.widget->setFocus();
    return true;
}

} // namespace clautolisp
