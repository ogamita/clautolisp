#include "player.hpp"
#include "opendcl_lists.hpp"

#include <QAbstractButton>
#include <QApplication>
#include <QKeyEvent>
#include <QLineEdit>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QTabWidget>
#include <QTimer>

#include <fstream>
#include <iostream>
#include <set>
#include <stdexcept>

namespace clautolisp {

namespace {

const int pause = 20;                   // milliseconds between two actions
const int patience = 20000;             // the time a form has to appear

void press(QWidget* widget, int key, const QString& text = QString()) {
    QKeyEvent down(QEvent::KeyPress, key, Qt::NoModifier, text);
    QKeyEvent up(QEvent::KeyRelease, key, Qt::NoModifier, text);
    QPointer<QWidget> target(widget);
    QApplication::sendEvent(widget, &down);
    if (target) QApplication::sendEvent(target, &up);
}

void clickAt(QWidget* widget, QPointF at, Qt::KeyboardModifiers modifiers = {},
             QEvent::Type type = QEvent::MouseButtonPress);

void click(QWidget* widget) {
    QPointF at(widget->rect().center());
    if (qobject_cast<QAbstractButton*>(widget)) {
        at.setX(qMin(8, widget->width() / 2));  // on the mark, not beside it
    }
    clickAt(widget, at);
}

void clickAt(QWidget* widget, QPointF at, Qt::KeyboardModifiers modifiers,
             QEvent::Type type) {
    QPointF global(widget->mapToGlobal(at.toPoint()));
    QMouseEvent down(type, at, global, Qt::LeftButton, Qt::LeftButton, modifiers);
    QMouseEvent up(QEvent::MouseButtonRelease, at, global, Qt::LeftButton,
                   Qt::NoButton, modifiers);
    if (widget->focusPolicy() & Qt::ClickFocus) widget->setFocus();
    QPointer<QWidget> target(widget);
    QApplication::sendEvent(widget, &down);
    if (target) QApplication::sendEvent(target, &up);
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
        "DROP", "DOUBLE-CLICK"};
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
    FormWindow* window = server_.windowNamed(decodeText(action[1]));
    if (!window) return false;
    if (what == "CLOSE") {
        window->close();
        return true;
    }
    if (action.size() < 3) return false;
    if (what == "KEY") {
        const std::string& key = action[2].asKeyword();
        QWidget* target = window->focusWidget() ? window->focusWidget()
                                                : window;
        if (key == "ENTER") press(target, Qt::Key_Return, "\r");
        else if (key == "ESCAPE") press(target, Qt::Key_Escape);
        else if (key == "TAB") press(target, Qt::Key_Tab, "\t");
        else return false;
        return true;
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
        if (combo) {
            // What the list does, without the time it wants between two clicks.
            if (index < 0 || index >= combo->count()) return false;
            combo->hidePopup();
            combo->setCurrentIndex(index);
            emit combo->activated(index);
            return true;
        }
        auto* list = qobject_cast<QListWidget*>(listOf(widget));
        QListWidgetItem* item = list ? list->item(index) : nullptr;
        if (!item) return false;
        list->scrollToItem(item);
        if (box) box->setFocus();
        clickAt(list->viewport(), list->visualItemRect(item).center(),
                action.size() > 4 && isTrue(action[4]) ? Qt::ControlModifier
                                                       : Qt::NoModifier);
        return true;
    }
    if (what == "TAB") {
        auto* tabs = qobject_cast<QTabWidget*>(widget);
        if (!tabs) return false;
        tabs->setCurrentIndex(static_cast<int>(action[3].asInt()));
        return true;
    }
    // TYPE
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
