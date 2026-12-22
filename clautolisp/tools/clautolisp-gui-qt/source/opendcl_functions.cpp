// The functions dcl-Form-... and dcl-Control-..., for any form or control.

#include "opendcl_form.hpp"

#include <QGuiApplication>
#include <QScreen>
#include <QTimer>
#include <QToolTip>

#include <algorithm>
#include <stdexcept>

namespace clautolisp {

namespace {

Sexp number(long long value) { return Sexp::makeInt(value); }

// The argument I; FALLBACK when there is none.
int integer(const SexpList& arguments, size_t i, int fallback) {
    if (i >= arguments.size() || arguments[i].type() != Sexp::Type::Integer) {
        return fallback;
    }
    return static_cast<int>(
        qBound(-1000000000LL, static_cast<long long>(arguments[i].asInt()),
               1000000000LL));
}

Sexp rectangle(const QRect& place) {
    return Sexp::makeList({number(place.x()), number(place.y()),
                           number(place.width()), number(place.height())});
}

void showToolTip(QWidget* widget, const SexpList& arguments) {
    if (widget->toolTip().isEmpty()) return;
    QPoint at(integer(arguments, 0, -1), integer(arguments, 1, -1));
    if (at == QPoint(-1, -1)) at = widget->mapToGlobal(widget->rect().center());
    const int hour = 3600 * 1000;       // it goes with a click
    QToolTip::showText(at, widget->toolTip(), widget, QRect(), hour);
}

} // namespace

// ---- FormWindow -------------------------------------------------------------

void FormWindow::moveTo(QPoint at) {
    placed_ = true;
    move(at);
}

void FormWindow::resizeTo(int width, int height) {
    OpenDclObject& form = pane_->form();
    form.set("Width", number(width));
    form.set("Height", number(height));
    applySize();
    pane_->resizeNow(size());
}

void FormWindow::center() {
    const QScreen* where = screen() ? screen() : QGuiApplication::primaryScreen();
    if (!where) return;
    QRect all = where->geometry();
    QSize size = frameGeometry().size();
    moveTo(all.topLeft() + QPoint((all.width() - size.width()) / 2,
                                  (all.height() - size.height()) / 2));
}

bool FormWindow::enable(bool enabled) {
    bool before = isEnabled();
    if (!enabled && before) focused_ = focusWidget();
    setEnabled(enabled);
    if (enabled && !before && focused_) focused_->setFocus();
    return before;
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::resizeNow(QSize size) {
    resize(size);
    place();
    // even when it is the size the form has: clautolisp does not know it
    for (const char* name : {"Width", "Height"}) {
        Sexp value = number(name[0] == 'W' ? width() : height());
        if (!spec_.itself.has(name)) continue;
        spec_.itself.set(name, value);
        reporter_.changed(fid_, 0, name, value);
    }
    reportGeometry(false);
}

void FormPane::startTimer(int milliseconds) {
    if (!timer_) {
        timer_ = new QTimer(this);
        timer_->setSingleShot(true);
        connect(timer_, &QTimer::timeout, this, [this]() {
            QString name = spec_.itself.eventName("Timer");
            if (!name.isEmpty()) reporter_.event(fid_, 0, name, {});
        });
    }
    timer_->start(milliseconds);
}

Sexp FormPane::callForm(const QString& name, const SexpList& arguments) {
    auto* window = dynamic_cast<FormWindow*>(parentWidget());
    QWidget* top = window ? static_cast<QWidget*>(window) : this;
    const Sexp yes = Sexp::makeBool(true), no = Sexp::makeNil();
    int first = integer(arguments, 0, -1), second = integer(arguments, 1, -1);
    if (name == "Form-StartTimer") {
        if (first >= 0) {
            startTimer(first);
            return yes;
        }
        bool active = timer_ && timer_->isActive();
        if (active) timer_->stop();
        return Sexp::makeBool(active);
    }
    if (name == "Form-IsEnabled") return Sexp::makeBool(top->isEnabled());
    if (name == "Form-IsVisible") return Sexp::makeBool(top->isVisible());
    if (name == "Form-Enable") {
        bool enabled = isTrue(arguments.at(0));
        bool before = top->isEnabled();
        if (window) window->enable(enabled);
        else setEnabled(enabled);
        return Sexp::makeBool(!before);
    }
    if (name == "Form-RecalcLayout") {
        place();
        update();
        return yes;
    }
    if (name == "Control-GetPos") {
        // that of a window with its frame, on the screen
        return rectangle(window ? window->frameGeometry() : geometry());
    }
    if (name == "Control-GetHWND") {
        return number(static_cast<long long>(this->window()->winId()));
    }
    if (name == "Control-Redraw") {
        top->repaint();
        return yes;
    }
    if (name == "Control-SetFocus") {
        if (!top->isVisible()) return no;
        this->window()->activateWindow();
        return yes;
    }
    if (name == "Control-ShowToolTip") return yes;
    if (name == "Control-ZOrder") {
        if (first) top->raise();
        else top->lower();
        return yes;
    }
    // The page of a tab has the place its tab strip gives it.
    if (!window) return no;
    if (name == "Form-Hide") {
        if (isTrue(arguments.at(0))) {
            window->hide();
        } else if (!window->isVisible()) {
            window->show();
            window->activateWindow();
        }
        return yes;
    }
    if (name == "Form-Center") {
        if (first > 0 && second > 0) window->resizeTo(first, second);
        window->center();
        return yes;
    }
    if (name == "Form-Resize") {
        if (first <= 0 || second <= 0) return no;
        window->resizeTo(first, second);
        return yes;
    }
    if (name == "Control-SetPos") {
        window->moveTo(QPoint(first, second));
        int width = integer(arguments, 2, -1), height = integer(arguments, 3, -1);
        if (width > 0 || height > 0) {
            // these have the frame in them
            QSize frame = window->frameGeometry().size() - window->size();
            window->resizeTo(
                width > 0 ? qMax(1, width - frame.width()) : window->width(),
                height > 0 ? qMax(1, height - frame.height()) : window->height());
        }
        return yes;
    }
    throw std::invalid_argument("no such function");
}

Sexp FormPane::callControl(Control& control, const QString& name,
                           const SexpList& arguments) {
    QWidget* widget = control.widget;
    const Sexp yes = Sexp::makeBool(true);
    if (name == "Control-GetPos") {
        return rectangle(QRect(control.x.lead, control.y.lead, control.x.size,
                               control.y.size));
    }
    if (name == "Control-SetPos") {
        setGeometryProperty(control, "Left", integer(arguments, 0, 0));
        setGeometryProperty(control, "Top", integer(arguments, 1, 0));
        int width = integer(arguments, 2, -1), height = integer(arguments, 3, -1);
        if (width >= 0) setGeometryProperty(control, "Width", width);
        if (height >= 0) setGeometryProperty(control, "Height", height);
        reportGeometry(false);
        return yes;
    }
    if (name == "Control-GetHWND") {
        // the controls have no window of their own
        return number(static_cast<long long>(window()->winId()));
    }
    if (name == "Control-Redraw") {
        widget->repaint();
        return yes;
    }
    if (name == "Control-SetFocus") {
        if (!widget->isVisible()) return Sexp::makeNil();
        if (widget->focusPolicy() != Qt::NoFocus) widget->setFocus();
        return yes;
    }
    if (name == "Control-ShowToolTip") {
        showToolTip(widget, arguments);
        return yes;
    }
    if (name == "Control-ZOrder") {
        bool top = integer(arguments, 0, 0) == 1;
        order_.erase(std::find(order_.begin(), order_.end(), &control));
        order_.insert(top ? order_.begin() : order_.end(), &control);
        if (top) widget->raise();
        else widget->lower();
        orderTabs();
        return yes;
    }
    throw std::invalid_argument("no such function");
}

// The Tab key goes through the controls in their order, from the first one, which
// has the focus when the form appears. QWidget::setTabOrder only sets which one comes
// after which, in a circle, and it ignores a widget that the Tab key skips: start_,
// that nobody sees, is there to say where the circle begins.
void FormPane::orderTabs() {
    start_->setFocusPolicy(Qt::TabFocus);
    QWidget* previous = start_;
    for (Control* control : order_) {
        if (!(control->widget->focusPolicy() & Qt::TabFocus)) continue;
        QWidget::setTabOrder(previous, control->widget);
        previous = control->widget;
    }
    start_->setFocusPolicy(Qt::NoFocus);
}

} // namespace clautolisp
