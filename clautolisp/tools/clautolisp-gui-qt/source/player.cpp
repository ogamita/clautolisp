#include "player.hpp"
#include "opendcl_grid.hpp"
#include "opendcl_choices.hpp"
#include "opendcl_colors.hpp"
#include "opendcl_drag.hpp"
#include "opendcl_files.hpp"
#include "opendcl_lists.hpp"
#include "opendcl_pictures.hpp"
#include "opendcl_table.hpp"
#include "opendcl_tree.hpp"

#include <QTextBrowser>
#include <QAbstractButton>
#include <QApplication>
#include <QDropEvent>
#include <QEventLoop>
#include <QFileDialog>
#include <QHeaderView>
#include <QKeyEvent>
#include <QLineEdit>
#include <QMimeData>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QSlider>
#include <QTabWidget>
#include <QTimer>
#include <QTreeWidget>
#include <QUrl>

#include <fstream>
#include <iostream>
#include <set>
#include <stdexcept>

namespace clautolisp {

namespace {

const int pause = 20;                   // milliseconds between two actions
const int patience = 20000;             // the time a form has to appear
const int activation = 1000;            // and then to become the active window

void press(QWidget* widget, int key, const QString& text = QString()) {
    QKeyEvent down(QEvent::KeyPress, key, Qt::NoModifier, text);
    QKeyEvent up(QEvent::KeyRelease, key, Qt::NoModifier, text);
    QPointer<QWidget> target(widget);
    QApplication::sendEvent(widget, &down);
    if (target) QApplication::sendEvent(target, &up);
}

void clickAt(QWidget* widget, QPointF at, Qt::KeyboardModifiers modifiers = {},
             QEvent::Type type = QEvent::MouseButtonPress,
             Qt::MouseButton button = Qt::LeftButton);

// Press at FROM, a point of WIDGET, and release at TO.
void drag(QWidget* widget, QPoint from, QPoint to) {
    QPoint begin = widget->mapToGlobal(from), end = widget->mapToGlobal(to);
    auto send = [widget](QEvent::Type type, QPoint global,
                         Qt::MouseButton button, Qt::MouseButtons buttons) {
        // WIDGET itself moves when it is a splitter
        QMouseEvent event(type, QPointF(widget->mapFromGlobal(global)),
                          QPointF(global), button, buttons, Qt::NoModifier);
        QApplication::sendEvent(widget, &event);
    };
    send(QEvent::MouseButtonPress, begin, Qt::LeftButton, Qt::LeftButton);
    send(QEvent::MouseMove, (begin + end) / 2, Qt::NoButton, Qt::LeftButton);
    send(QEvent::MouseMove, end, Qt::NoButton, Qt::LeftButton);
    send(QEvent::MouseButtonRelease, end, Qt::LeftButton, Qt::NoButton);
}

void click(QWidget* widget) {
    QPointF at(widget->rect().center());
    if (qobject_cast<QAbstractButton*>(widget)) {
        at.setX(qMin(8, widget->width() / 2));  // on the mark, not beside it
    }
    clickAt(widget, at);
}

void clickAt(QWidget* widget, QPointF at, Qt::KeyboardModifiers modifiers,
             QEvent::Type type, Qt::MouseButton button) {
    QPointF global(widget->mapToGlobal(at.toPoint()));
    QMouseEvent down(type, at, global, button, button, modifiers);
    QMouseEvent up(QEvent::MouseButtonRelease, at, global, button,
                   Qt::NoButton, modifiers);
    if (widget->focusPolicy() & Qt::ClickFocus) widget->setFocus();
    QPointer<QWidget> target(widget);
    QApplication::sendEvent(widget, &down);
    if (target) QApplication::sendEvent(target, &up);
}

// The colours of some points of WIDGET: ACTION is (:pixels WINDOW NAME X Y ...).
void writePixels(QWidget* widget, const SexpList& action) {
    QImage image = widget->grab().toImage();
    SexpList colors{Sexp::makeKeyword("PIXELS"), action[2]};
    for (size_t i = 3; i + 1 < action.size(); i += 2) {
        QPoint at(static_cast<int>(action[i].asInt()),
                  static_cast<int>(action[i + 1].asInt()));
        colors.push_back(Sexp::makeString(
            image.pixelColor(at).name().toStdString()));
    }
    writeMessage(std::cout, Sexp::makeList(std::move(colors)));
}

// The key KEY, such as ENTER, for WIDGET.
bool pressNamed(QWidget* target, const std::string& key) {
    if (key == "ENTER") press(target, Qt::Key_Return, "\r");
    else if (key == "ESCAPE") press(target, Qt::Key_Escape);
    else if (key == "TAB") press(target, Qt::Key_Tab, "\t");
    else if (key == "SPACE") press(target, Qt::Key_Space, " ");
    else if (key == "LEFT") press(target, Qt::Key_Left);
    else if (key == "RIGHT") press(target, Qt::Key_Right);
    else if (key == "UP") press(target, Qt::Key_Up);
    else if (key == "DOWN") press(target, Qt::Key_Down);
    else if (key == "PAGE-UP") press(target, Qt::Key_PageUp);
    else if (key == "PAGE-DOWN") press(target, Qt::Key_PageDown);
    else if (key == "HOME") press(target, Qt::Key_Home);
    else if (key == "END") press(target, Qt::Key_End);
    else return false;
    return true;
}

// What ACTION asks of TILE, in a dialog of DCL: (:click DIALOG KEY [ROW | X Y]),
// (:double-click DIALOG KEY ROW), (:type DIALOG KEY TEXT), (:key DIALOG KEY NAME),
// (:drag DIALOG KEY VALUE), which drags a slider to a value.
bool performOnTile(QWidget* tile, const SexpList& action) {
    const std::string& what = action[0].asKeyword();
    if (!tile->isEnabled()) return false;
    if (what == "TYPE" && action.size() > 3) {
        tile->setFocus();
        for (const QChar& c : decodeText(action[3])) press(tile, 0, c);
        return true;
    }
    if (what == "KEY" && action.size() > 3) {
        tile->setFocus();
        return pressNamed(tile, action[3].asKeyword());
    }
    if (what == "DRAG" && action.size() > 3) {
        auto* slider = qobject_cast<QSlider*>(tile);
        if (!slider) return false;
        slider->setSliderDown(true);
        slider->setSliderPosition(static_cast<int>(action[3].asInt()));
        slider->setSliderDown(false);
        return true;
    }
    if (what != "CLICK" && what != "DOUBLE-CLICK") return false;
    if (action.size() == 5) {
        clickAt(tile, QPointF(static_cast<int>(action[3].asInt()),
                              static_cast<int>(action[4].asInt())));
        return true;
    }
    if (action.size() == 4) {
        auto* view = qobject_cast<QAbstractItemView*>(tile);
        QModelIndex row = view ? view->model()->index(static_cast<int>(action[3].asInt()), 0) : QModelIndex();
        if (!row.isValid()) return false;
        const QPointF at(view->visualRect(row).center());
        clickAt(view->viewport(), at);
        if (what == "DOUBLE-CLICK") {
            clickAt(view->viewport(), at, {}, QEvent::MouseButtonDblClick);
        }
        return true;
    }
    click(tile);
    return true;
}

// The part of WIDGET that gets the mouse and the point of it that PLACE means: a
// row, the text of an item of a tree, (X Y), or the middle for nil. Null if there
// is no such place.
QWidget* spot(QWidget* widget, const Sexp& place, QPoint& at) {
    auto* list = dynamic_cast<ListView*>(widget);
    auto* area = qobject_cast<QAbstractScrollArea*>(widget);
    QAbstractItemView* view = list ? list->view()
                                   : qobject_cast<QAbstractItemView*>(widget);
    QWidget* target = view ? view->viewport() : area ? area->viewport() : widget;
    at = target->rect().center();
    if (place.type() == Sexp::Type::List && place.asList().size() == 2) {
        at = QPoint(static_cast<int>(place.asList()[0].asInt()),
                    static_cast<int>(place.asList()[1].asInt()));
    } else if (place.type() == Sexp::Type::Integer) {
        if (!view) return nullptr;
        QModelIndex row = view->model()->index(static_cast<int>(place.asInt()), 0);
        if (!row.isValid()) return nullptr;
        at = view->visualRect(row).center();
    } else if (place.type() == Sexp::Type::String) {
        auto* tree = dynamic_cast<Tree*>(widget);
        TreeItem* item = tree ? tree->itemWithText(decodeText(place)) : nullptr;
        if (!item || !tree->labelRect(item).isValid()) return nullptr;
        at = tree->labelRect(item).center();
    }
    return target;
}

// Drag DATA over TARGET and drop it at AT, giving the program the time to answer.
Qt::DropAction dropAt(QPointer<QWidget> target, QPoint at, const QMimeData& data,
                      Qt::DropActions actions, Qt::KeyboardModifiers keys) {
    auto pass = []() {
        QEventLoop loop;
        QTimer::singleShot(5 * pause, &loop, &QEventLoop::quit);
        loop.exec();
    };
    QDragEnterEvent enter(at, actions, &data, Qt::LeftButton, keys);
    if (!target || !target->acceptDrops()) return Qt::IgnoreAction;
    QApplication::sendEvent(target, &enter);
    if (!enter.isAccepted()) return Qt::IgnoreAction;
    pass();
    if (!target) return Qt::IgnoreAction;
    QDragMoveEvent move(at, actions, &data, Qt::LeftButton, keys);
    QApplication::sendEvent(target, &move);
    pass();                             // a handler may have been asked
    if (!target) return Qt::IgnoreAction;
    QDragMoveEvent again(at, actions, &data, Qt::LeftButton, keys);
    QApplication::sendEvent(target, &again);
    if (!again.isAccepted()) {
        QDragLeaveEvent leave;
        QApplication::sendEvent(target, &leave);
        return Qt::IgnoreAction;
    }
    QDropEvent drop(at, actions, &data, Qt::LeftButton, keys);
    QApplication::sendEvent(target, &drop);
    return drop.isAccepted() ? drop.dropAction() : Qt::IgnoreAction;
}

// Drag from FROM, a point of SOURCE, to TO, a point of TARGET.
void dragAndDrop(QPointer<QWidget> source, QPoint from, QPointer<QWidget> target,
                 QPoint to, Qt::KeyboardModifiers keys) {
    if (!source) return;
    Dragging::perform = [target, to, keys](QDrag& drag, Qt::DropActions actions) {
        return dropAt(target, to, *drag.mimeData(), actions, keys);
    };
    auto send = [&source](QEvent::Type type, QPoint at, Qt::MouseButton button,
                          Qt::MouseButtons buttons) {
        if (!source) return;
        QMouseEvent event(type, QPointF(at), source->mapToGlobal(QPointF(at)),
                          button, buttons, Qt::NoModifier);
        QApplication::sendEvent(source, &event);
    };
    send(QEvent::MouseButtonPress, from, Qt::LeftButton, Qt::LeftButton);
    send(QEvent::MouseMove, from + QPoint(1, 0), Qt::NoButton, Qt::LeftButton);
    send(QEvent::MouseMove,
         from + QPoint(QApplication::startDragDistance() + 1, 0), Qt::NoButton,
         Qt::LeftButton);
    // Nothing is dragged, unless the program is still asked.
    QTimer::singleShot(10 * pause, qApp, [source, from]() {
        if (!Dragging::perform) return;
        Dragging::perform = nullptr;
        if (!source) return;
        QMouseEvent up(QEvent::MouseButtonRelease, QPointF(from),
                       source->mapToGlobal(QPointF(from)), Qt::LeftButton,
                       Qt::NoButton, Qt::NoModifier);
        QApplication::sendEvent(source, &up);
    });
}

// The action (:answer TITLE WHAT ...) for a dialog that is not a form. Return false
// when there is none yet.
bool answerDialog(const SexpList& action) {
    const QString title = decodeText(action[1]);
    const Sexp& what = action[2];
    for (QWidget* window : QApplication::topLevelWidgets()) {
        auto* dialog = qobject_cast<QDialog*>(window);
        if (!dialog || !dialog->isVisible() || dialog->windowTitle() != title ||
            dynamic_cast<FormWindow*>(window)) {
            continue;
        }
        if (what.type() == Sexp::Type::Integer) {
            if (auto* colors = dynamic_cast<ColorTable*>(
                    dialog->findChild<QWidget*>("colors"))) {
                clickAt(colors, colors->placeOf(static_cast<int>(what.asInt()))
                                    .center());
                return true;
            }
            auto* list = dialog->findChild<QTreeWidget*>("items");
            QTreeWidgetItem* item =
                list ? list->topLevelItem(static_cast<int>(what.asInt())) : nullptr;
            if (!item) return false;
            list->scrollToItem(item);
            clickAt(list->viewport(), list->visualItemRect(item).center());
            return true;
        }
        if (what.type() == Sexp::Type::Keyword) {
            QWidget* target = dialog->focusWidget() ? dialog->focusWidget() : dialog;
            press(target, what.asKeyword() == "ENTER" ? Qt::Key_Return
                                                      : Qt::Key_Escape);
            return true;
        }
        const QString text = decodeText(what);
        if (action.size() > 3) {
            auto* name = dialog->findChild<QLineEdit*>("fileNameEdit");
            if (!name) name = dialog->findChild<QLineEdit*>("color");
            if (!name) return false;
            name->setFocus();
            name->setText(text);
            return QMetaObject::invokeMethod(dialog, "accept");
        }
        for (auto* button : dialog->findChildren<QAbstractButton*>()) {
            if (button->text().remove('&') == text && button->isEnabled()) {
                click(button);
                return true;
            }
        }
        return false;
    }
    return false;
}

} // namespace

Player::Player(const std::string& file, OpenDclServer& server,
               std::function<void(const Sexp&)> message, bool alone,
               QObject* parent)
    : QObject(parent), server_(server), message_(std::move(message)),
      alone_(alone) {
    std::ifstream in(file);
    if (!in) throw std::runtime_error("cannot read " + file);
    SexpReader reader(in);
    Sexp form;
    while (reader.readMessage(form)) {
        if (form.type() != Sexp::Type::List || form.asList().empty() ||
            form.asList()[0].type() != Sexp::Type::Keyword) {
            throw std::runtime_error(file + ": not a list with a keyword");
        }
        script_.push_back(form);
    }
    waiting_.start();
    QTimer::singleShot(pause, this, &Player::step);
}

void Player::step() {
    if (next_ >= script_.size()) {
        if (alone_) QApplication::exit(0);
        return;
    }
    // The script may end the program from inside an action.
    const Sexp action = script_[next_];
    int delay = pause;
    if (action.asList()[0].asKeyword() == "WAIT" &&
        action.asList().size() == 2) {
        delay = static_cast<int>(action.asList()[1].asInt());
        ++next_;
        waiting_.restart();
    } else if (perform(action.asList())) {
        ++next_;
        waiting_.restart();
    } else if (waiting_.elapsed() > patience) {
        std::cerr << "[gui-qt] script: cannot do ";
        writeMessage(std::cerr, action);
        QApplication::exit(3);
        return;
    }
    QTimer::singleShot(delay, this, &Player::step);
}

bool Player::perform(const SexpList& action) {
    static const std::set<std::string> known = {
        "CLICK", "TYPE", "KEY", "TAB", "RESIZE", "CLOSE", "GRAB", "SELECT",
        "DROP", "DOUBLE-CLICK", "RIGHT-CLICK", "DRAG", "PIXELS",
        "CELL", "HEADER", "CHOOSE", "FILE-TYPE", "ITEM", "DAY", "ENTER", "LEAVE",
        "MOVE", "DRAG-DROP", "DROP-ON", "ANSWER", "NEXT"};
    const std::string& what = action[0].asKeyword();
    if (what == "QUIT") {
        QApplication::exit(0);
        return true;
    }
    if (!known.count(what)) {
        message_(Sexp::makeList(action));
        return true;
    }
    if (action.size() < 2) return false;
    if (what == "ANSWER") return action.size() > 2 && answerDialog(action);
    FormWindow* window = server_.windowNamed(decodeText(action[1]));
    if (!window) {
        // a dialog of DCL, by its label, and a tile, by its key
        if (!alone_ || action.size() < 3) return false;
        for (QWidget* dialog : QApplication::topLevelWidgets()) {
            auto* tile = dialog->findChild<QWidget*>(decodeText(action[2]));
            if (tile && dialog->isVisible() &&
                dialog->windowTitle() == decodeText(action[1])) {
                if (what == "PIXELS") writePixels(tile, action);
                else return performOnTile(tile, action);
                return true;
            }
        }
        return false;
    }
    if (what == "NEXT") return !met_.contains(window);
    // Nobody does anything in a form before it has the focus, which comes a little
    // after it appears; without a window manager it may never come.
    if (!met_.contains(window)) {
        if (!window->isActiveWindow() && waiting_.elapsed() < activation) {
            return false;
        }
        met_.append(window);
    }
    if (what == "CLOSE") {
        window->close();
        return true;
    }
    if (what == "ENTER") {
        QPointF at(window->rect().center());
        QEnterEvent enter(at, at, window->mapToGlobal(at));
        QApplication::sendEvent(window, &enter);
        return true;
    }
    if (what == "LEAVE") {
        QEvent leave(QEvent::Leave);
        QApplication::sendEvent(window, &leave);
        return true;
    }
    if (action.size() < 3) return false;
    if (what == "KEY") {
        const std::string& key = action[2].asKeyword();
        QWidget* target = window->focusWidget() ? window->focusWidget()
                                                : window;
        return pressNamed(target, key);
    }
    if (what == "GRAB") {
        return window->grab().save(decodeText(action[2]));
    }
    if (what == "RESIZE") {
        if (action.size() < 4) return false;
        window->resize(static_cast<int>(action[2].asInt()),
                       static_cast<int>(action[3].asInt()));
        return true;
    }
    QWidget* widget = window->pane()->widgetNamed(decodeText(action[2]));
    if (!widget || !widget->isVisible() || !widget->isEnabled()) return false;
    auto* grid = dynamic_cast<Grid*>(widget);
    if (grid && (what == "CLICK" || what == "SELECT" || what == "TYPE")) {
        // in the cell the user edits
        widget = grid->editor();
        if (!widget) return false;
    }
    if (what == "CHOOSE") {
        auto* dialog = grid ? grid->findChild<QFileDialog*>()
                            : qobject_cast<QFileDialog*>(widget);
        if (!dialog || !dialog->isVisible() || action.size() < 4) return false;
        auto* name = dialog->findChild<QLineEdit*>("fileNameEdit");
        if (!name) return false;
        name->setFocus();
        name->setText(decodeText(action[3]));
        return QMetaObject::invokeMethod(dialog, "accept");
    }
    if (what == "FILE-TYPE") {
        auto* types = widget->findChild<QComboBox*>("fileTypeCombo");
        if (!types || action.size() < 4) return false;
        const int index = static_cast<int>(action[3].asInt());
        types->setCurrentIndex(index);
        emit types->activated(index);
        return true;
    }
    if (what == "DRAG-DROP" || what == "DROP-ON") {
        const bool other = what == "DROP-ON";   // from another program
        const size_t last = other ? 5 : 7;
        if (action.size() < last) return false;
        const Qt::KeyboardModifiers keys =
            action.size() > last && isTrue(action[last]) ? Qt::ControlModifier
                                                         : Qt::NoModifier;
        QPoint from, to;
        QWidget* source = spot(widget, action[3], from);
        if (!source) return false;
        if (other) {
            auto data = std::make_shared<QMimeData>();
            if (action[4].type() == Sexp::Type::List) {
                QList<QUrl> files;
                for (const Sexp& file : action[4].asList()) {
                    files.append(QUrl::fromLocalFile(decodeText(file)));
                }
                data->setUrls(files);
            } else {
                data->setText(decodeText(action[4]));
            }
            QTimer::singleShot(0, this,
                               [target = QPointer<QWidget>(source), from, data, keys]() {
                dropAt(target, from, *data, Qt::CopyAction | Qt::MoveAction, keys);
            });
            return true;
        }
        FormWindow* second = server_.windowNamed(decodeText(action[4]));
        QWidget* target =
            second ? second->pane()->widgetNamed(decodeText(action[5])) : nullptr;
        if (!target || !(target = spot(target, action[6], to))) return false;
        QTimer::singleShot(0, this, [source = QPointer<QWidget>(source), from,
                                     target = QPointer<QWidget>(target), to, keys]() {
            dragAndDrop(source, from, target, to, keys);
        });
        return true;
    }
    auto* options = dynamic_cast<OptionList*>(widget);
    if (what == "CLICK" && action.size() == 5) {
        auto* page = qobject_cast<QTextBrowser*>(widget);
        clickAt(options ? options->viewport() : page ? page->viewport() : widget, QPoint(static_cast<int>(action[3].asInt()),
                               static_cast<int>(action[4].asInt())),
                {}, QEvent::MouseButtonPress, Qt::LeftButton);
        return true;
    }
    if (what == "CLICK") {
        click(widget);
        return true;
    }
    auto* box = dynamic_cast<ListBox*>(widget);
    auto* combo = dynamic_cast<ComboBox*>(widget);
    if (what == "DROP") {
        if (!combo) return false;
        combo->setFocus();
        combo->showPopup();
        return true;
    }
    if (what == "MOVE") {
        if (action.size() < 5) return false;
        auto* area = qobject_cast<QAbstractScrollArea*>(widget);
        QWidget* target = area ? area->viewport() : widget;
        QPointF at(static_cast<int>(action[3].asInt()),
                   static_cast<int>(action[4].asInt()));
        QMouseEvent move(QEvent::MouseMove, at, target->mapToGlobal(at),
                         Qt::NoButton, Qt::NoButton, Qt::NoModifier);
        QApplication::sendEvent(target, &move);
        return true;
    }
    if (what == "RIGHT-CLICK") {
        clickAt(widget, widget->rect().center(), {},
                QEvent::MouseButtonPress, Qt::RightButton);
        return true;
    }
    if (what == "DRAG" && action.size() == 7) {
        auto number = [&action](size_t i) {
            return static_cast<int>(action[i].asInt());
        };
        drag(widget, QPoint(number(3), number(4)), QPoint(number(5), number(6)));
        return true;
    }
    if (what == "PIXELS") {
        // Only without a program at the other end: it does not expect this.
        if (alone_) writePixels(widget, action);
        return true;
    }
    if (what == "DOUBLE-CLICK" && options) {
        if (options->current() < 0) return false;
        clickAt(options->viewport(),
                options->visualItemRect(options->item(options->current())).center(),
                {}, QEvent::MouseButtonDblClick);
        return true;
    }
    if (what == "DOUBLE-CLICK" && !box) {
        clickAt(widget, widget->rect().center(), {},
                QEvent::MouseButtonDblClick);
        return true;
    }
    if (what == "DOUBLE-CLICK") {
        if (!box || !box->currentItem()) return false;
        clickAt(box->viewport(),
                box->visualItemRect(box->currentItem()).center(), {},
                QEvent::MouseButtonDblClick);
        return true;
    }
    if (action.size() < 4) return false;
    if (what == "SELECT") {
        int index = static_cast<int>(action[3].asInt());
        if (auto* files = dynamic_cast<FileExplorer*>(widget)) {
            // once the folder has been read
            QAbstractItemView* list = files->view();
            const QModelIndex row = list->model()->index(index, 0, list->rootIndex());
            if (!row.isValid()) return false;
            list->setFocus();
            clickAt(list->viewport(), list->visualRect(row).center(),
                    action.size() > 4 && isTrue(action[4]) ? Qt::ControlModifier
                                                           : Qt::NoModifier);
            return true;
        }
        if (combo) {
            // What the list does, without the time it wants between two clicks.
            if (index < 0 || index >= combo->count()) return false;
            combo->hidePopup();
            combo->setCurrentIndex(index);
            emit combo->activated(index);
            return true;
        }
        auto* list = qobject_cast<QListWidget*>(listOf(widget));
        if (!list) list = dynamic_cast<OptionList*>(widget);
        QListWidgetItem* item = list ? list->item(index) : nullptr;
        if (!item) return false;
        list->scrollToItem(item);
        if (!combo) list->setFocus();
        clickAt(list->viewport(), list->visualItemRect(item).center(),
                action.size() > 4 && isTrue(action[4]) ? Qt::ControlModifier
                                                       : Qt::NoModifier);
        return true;
    }
    if (what == "DAY") {
        auto* calendar = dynamic_cast<Calendar*>(widget);
        const SexpList& day = action[3].asList();
        if (!calendar || day.size() != 3) return false;
        QRect place = calendar->dayRect(QDate(static_cast<int>(day[0].asInt()),
                                              static_cast<int>(day[1].asInt()),
                                              static_cast<int>(day[2].asInt())));
        if (place.isEmpty()) return false;
        clickAt(calendar, place.center(),
                action.size() > 4 && isTrue(action[4]) ? Qt::ShiftModifier
                                                       : Qt::NoModifier);
        return true;
    }
    if (what == "TAB") {
        auto* tabs = dynamic_cast<TabStrip*>(widget);
        if (!tabs) return false;
        QRect place = tabs->tabPlace(static_cast<int>(action[3].asInt()));
        if (place.isEmpty()) return false;
        clickAt(tabs->tabBar(), place.center());
        return true;
    }
    auto* list = dynamic_cast<ListView*>(widget);
    if (what == "HEADER") {
        QHeaderView* header = list ? list->table->header()
                              : grid ? grid->horizontalHeader() : nullptr;
        int column = static_cast<int>(action[3].asInt());
        if (!header || column >= header->count()) return false;
        if (action.size() > 4) {        // draw it wider or narrower
            header->resizeSection(column, static_cast<int>(action[4].asInt()));
            return true;
        }
        clickAt(header->viewport(),
                QPointF(header->sectionViewportPosition(column) +
                            header->sectionSize(column) / 2,
                        header->height() / 2));
        return true;
    }
    auto* tree = dynamic_cast<Tree*>(widget);
    if (what == "ITEM") {
        TreeItem* item =
            tree ? tree->itemWithText(decodeText(action[3])) : nullptr;
        if (!item) return false;
        std::string how = action.size() > 4 ? action[4].asKeyword() : "";
        tree->scrollToItem(item);
        tree->setFocus();
        QRect place = how == "BUTTON" ? tree->buttonRect(item)
                                      : tree->labelRect(item);
        if (!place.isValid()) return false;
        clickAt(tree->viewport(), place.center(), Qt::NoModifier,
                how == "DOUBLE" ? QEvent::MouseButtonDblClick
                                : QEvent::MouseButtonPress,
                how == "RIGHT" ? Qt::RightButton : Qt::LeftButton);
        return true;
    }
    if (what == "CELL") {
        QAbstractItemView* view = grid;
        if (list) view = list->view();
        if (!view || action.size() < 5) return false;
        QModelIndex cell =
            view->model()->index(static_cast<int>(action[3].asInt()),
                                 static_cast<int>(action[4].asInt()));
        if (!cell.isValid()) return false;
        std::string how = action.size() > 5 ? action[5].asKeyword() : "";
        view->scrollTo(cell);
        view->setFocus();
        clickAt(view->viewport(), view->visualRect(cell).center(),
                how == "CONTROL" ? Qt::ControlModifier : Qt::NoModifier,
                how == "DOUBLE" ? QEvent::MouseButtonDblClick
                                : QEvent::MouseButtonPress,
                how == "RIGHT" ? Qt::RightButton : Qt::LeftButton);
        return true;
    }
    // TYPE
    if (list || tree) {                 // in the edit box of a label
        widget = list ? list->delegate()->editor() : tree->editor();
        if (!widget) return false;
    }
    widget->setFocus();
    if (auto* line = qobject_cast<QLineEdit*>(widget)) line->selectAll();
    else if (QLineEdit* line = editOf(widget)) {
        line->selectAll();
        widget = line;
    }
    else if (auto* edit = qobject_cast<QPlainTextEdit*>(widget)) {
        edit->selectAll();
    }
    for (QChar letter : decodeText(action[3])) {
        press(widget, letter == '\n' ? int(Qt::Key_Return) : 0,
              QString(letter));
    }
    return true;
}

} // namespace clautolisp
