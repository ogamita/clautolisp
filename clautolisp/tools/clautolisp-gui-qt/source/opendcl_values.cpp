#include "opendcl_values.hpp"
#include "opendcl_form.hpp"

#include <QApplication>
#include <QDesktopServices>
#include <QDir>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QPainter>
#include <QStyleOption>
#include <QUrl>
#include <QWheelEvent>

#include <cmath>
#include <stdexcept>

namespace clautolisp {

// ---- Slider -----------------------------------------------------------------

Slider::Slider(QWidget* parent) : QSlider(Qt::Horizontal, parent) {
    connect(this, &QSlider::actionTriggered, this, [this]() {
        // the value follows, once this returns
        if (sliderPosition() != value()) moved_(sliderPosition());
    });
}

void Slider::setVertical(bool vertical) {
    setOrientation(vertical ? Qt::Vertical : Qt::Horizontal);
    setInvertedAppearance(vertical);    // Windows has the least at the top
}

// The keys go the way they do in Windows: up is towards the least.
void Slider::keyPressEvent(QKeyEvent* event) {
    switch (event->key()) {
        case Qt::Key_Left: case Qt::Key_Up:
            triggerAction(SliderSingleStepSub);
            return;
        case Qt::Key_Right: case Qt::Key_Down:
            triggerAction(SliderSingleStepAdd);
            return;
        case Qt::Key_PageUp: triggerAction(SliderPageStepSub); return;
        case Qt::Key_PageDown: triggerAction(SliderPageStepAdd); return;
        case Qt::Key_Home: triggerAction(SliderToMinimum); return;
        case Qt::Key_End: triggerAction(SliderToMaximum); return;
        default: event->ignore();
    }
}

// Beside the groove is as good as on it.
void Slider::mousePressEvent(QMouseEvent* event) {
    QStyleOptionSlider option;
    initStyleOption(&option);
    QPointF at = event->position();
    auto part = style()->hitTestComplexControl(QStyle::CC_Slider, &option,
                                               at.toPoint(), this);
    if (part != QStyle::SC_SliderHandle) {
        QRect groove = style()->subControlRect(
            QStyle::CC_Slider, &option, QStyle::SC_SliderGroove, this);
        if (orientation() == Qt::Horizontal) at.setY(groove.center().y());
        else at.setX(groove.center().x());
    }
    QMouseEvent moved(event->type(), at, event->globalPosition(),
                      event->button(), event->buttons(), event->modifiers());
    QSlider::mousePressEvent(&moved);
}

void Slider::mouseReleaseEvent(QMouseEvent* event) {
    QSlider::mouseReleaseEvent(event);
    if (event->button() == Qt::LeftButton) released_(value());
}

// ---- ScrollBar --------------------------------------------------------------

ScrollBar::ScrollBar(QWidget* parent) : QScrollBar(Qt::Horizontal, parent) {
    setContextMenuPolicy(Qt::NoContextMenu);
    setFocusPolicy(Qt::NoFocus);
    // At an end too, where an arrow changes nothing.
    connect(this, &QScrollBar::actionTriggered, this,
            [this]() { moved_(sliderPosition()); });
}

void ScrollBar::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    pressed_ = true;
    QScrollBar::mousePressEvent(event);
}

void ScrollBar::mouseReleaseEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton || !pressed_) return;
    pressed_ = false;
    bool dragged = isSliderDown();
    QScrollBar::mouseReleaseEvent(event);
    // Windows says where the button of the bar was left, then that it is over.
    if (dragged) ended_();
    ended_();
}

void ScrollBar::wheelEvent(QWheelEvent* event) { event->ignore(); }

// ---- SpinButton -------------------------------------------------------------

SpinButton::SpinButton(QWidget* parent) : QWidget(parent) {
    connect(&repeat_, &QTimer::timeout, this, [this]() {
        repeat_.setInterval(50);
        step();
    });
}

void SpinButton::setVertical(bool vertical) {
    vertical_ = vertical;
    update();
}

QRect SpinButton::arrowRect(bool up) const {
    if (vertical_) {
        int half = height() / 2;
        return up ? QRect(0, 0, width(), half)
                  : QRect(0, half, width(), height() - half);
    }
    int half = width() / 2;
    return up ? QRect(half, 0, width() - half, height())
              : QRect(0, 0, half, height());
}

void SpinButton::paintEvent(QPaintEvent*) {
    QPainter painter(this);
    for (bool up : {true, false}) {
        QStyleOption option;
        option.initFrom(this);
        option.rect = arrowRect(up);
        bool down = pressed_ == (up ? 1 : -1);
        option.state |= down ? QStyle::State_Sunken : QStyle::State_Raised;
        option.state &= ~(QStyle::State_HasFocus | QStyle::State_MouseOver);
        style()->drawPrimitive(QStyle::PE_PanelButtonBevel, &option, &painter,
                               this);
        int size = qMin(7, qMin(option.rect.width(), option.rect.height()) - 2);
        option.rect = QStyle::alignedRect(Qt::LeftToRight, Qt::AlignCenter,
                                          QSize(size, size), option.rect);
        style()->drawPrimitive(
            vertical_ ? (up ? QStyle::PE_IndicatorArrowUp
                            : QStyle::PE_IndicatorArrowDown)
                      : (up ? QStyle::PE_IndicatorArrowRight
                            : QStyle::PE_IndicatorArrowLeft),
            &option, &painter, this);
    }
}

// Faster after two seconds, and after five.
void SpinButton::step() {
    int by = since_.elapsed() >= 5000 ? 20 : since_.elapsed() >= 2000 ? 5 : 1;
    step_(pressed_ * by);
}

void SpinButton::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    QPoint at = event->position().toPoint();
    pressed_ = arrowRect(true).contains(at) ? 1 : -1;
    since_.start();
    repeat_.start(500);
    update();
    step();
}

void SpinButton::mouseReleaseEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    repeat_.stop();
    pressed_ = 0;
    update();
}

// Accepted, or the form would get it.
void SpinButton::mouseMoveEvent(QMouseEvent*) {}

void SpinButton::keyPressEvent(QKeyEvent* event) {
    int key = event->key();
    if (key == (vertical_ ? Qt::Key_Up : Qt::Key_Right)) step_(1);
    else if (key == (vertical_ ? Qt::Key_Down : Qt::Key_Left)) step_(-1);
    else event->ignore();
}

void SpinButton::changeEvent(QEvent* event) {
    if (event->type() == QEvent::EnabledChange && !isEnabled()) {
        repeat_.stop();
        pressed_ = 0;
    }
    QWidget::changeEvent(event);
}

// ---- AngleSlider ------------------------------------------------------------

namespace {
const int knobRadius = 7;
const double degree = 3.14159265358979323846 / 180;
}

AngleSlider::AngleSlider(QWidget* parent) : QWidget(parent) {}

void AngleSlider::setValue(int value) {
    value_ = qBound(0, value, 359);
    update();
}

QPoint AngleSlider::knob(int value) const {
    double radius = side() / 2.0 - knobRadius - 1;
    return QPointF(side() / 2.0 + radius * std::cos(value * degree),
                   side() / 2.0 - radius * std::sin(value * degree)).toPoint();
}

void AngleSlider::moveTo(int value) {
    if (value == value_) return;
    setValue(value);
    moved_(value_);
}

void AngleSlider::dragTo(QPointF at) {
    double x = at.x() - side() / 2.0, y = side() / 2.0 - at.y();
    if (x == 0 && y == 0) return;
    double angle = std::atan2(y, x) / degree;
    if (angle < 0) angle += 360;
    // the least more than what falls on a degree is still that degree
    moveTo(static_cast<int>(angle + 1e-6) % 360);
}

void AngleSlider::paintEvent(QPaintEvent*) {
    QPainter painter(this);
    painter.setRenderHint(QPainter::Antialiasing);
    QPointF middle(side() / 2.0, side() / 2.0);
    double radius = side() / 2.0 - knobRadius - 1;
    painter.setPen(QPen(palette().color(QPalette::Dark), 3));
    painter.setBrush(palette().button());
    painter.drawEllipse(middle, radius, radius);
    painter.setPen(QPen(palette().color(QPalette::Light), 1));
    painter.setBrush(Qt::NoBrush);
    painter.drawEllipse(middle, radius, radius);
    painter.setPen(QPen(palette().color(QPalette::Shadow), 1));
    painter.setBrush(dragging_ ? palette().dark() : palette().button());
    painter.drawEllipse(QPointF(knob(value_)), knobRadius - 1, knobRadius - 1);
    if (hasFocus()) {
        painter.setPen(QPen(palette().color(QPalette::WindowText), 1, Qt::DotLine));
        painter.drawEllipse(QPointF(knob(value_)), knobRadius - 4, knobRadius - 4);
    }
    painter.setPen(palette().color(QPalette::WindowText));
    painter.drawText(QRect(0, 0, side(), side()), Qt::AlignCenter,
                     QString::number(value_) + QChar(0xb0));
}

void AngleSlider::resizeEvent(QResizeEvent* event) {
    // Only the round part is there for the mouse.
    if (side() > 0) setMask(QRegion(0, 0, side(), side(), QRegion::Ellipse));
    QWidget::resizeEvent(event);
}

void AngleSlider::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    dragging_ = true;
    update();
    dragTo(event->position());
}

void AngleSlider::mouseMoveEvent(QMouseEvent* event) {
    if (dragging_) dragTo(event->position());
}

void AngleSlider::mouseReleaseEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton || !dragging_) return;
    dragging_ = false;
    update();
    dragTo(event->position());
}

void AngleSlider::keyPressEvent(QKeyEvent* event) {
    int by = 0;
    switch (event->key()) {
        case Qt::Key_Left: case Qt::Key_Down: by = -1; break;
        case Qt::Key_Right: case Qt::Key_Up: by = 1; break;
        case Qt::Key_PageDown: by = -10; break;
        case Qt::Key_PageUp: by = 10; break;
        default: event->ignore(); return;
    }
    moveTo((value_ + by + 360) % 360);
}

void AngleSlider::focusInEvent(QFocusEvent*) { update(); }
void AngleSlider::focusOutEvent(QFocusEvent*) { update(); }

// ---- ProgressBar ------------------------------------------------------------

ProgressBar::ProgressBar(QWidget* parent) : QProgressBar(parent) {
    setTextVisible(false);
    started_.start();
}

void ProgressBar::setPlain(bool plain) {
    plain_ = plain;
    update();
}

void ProgressBar::setSmooth(bool smooth) {
    smooth_ = smooth;
    update();
}

void ProgressBar::setLegend(Legend legend, const QStringList& captions) {
    legend_ = legend;
    captions_ = captions;
    update();
}

void ProgressBar::restart() {
    started_.restart();
    update();
}

double ProgressBar::done() const {
    double range = static_cast<double>(maximum()) - minimum();
    return range > 0 ? (static_cast<double>(value()) - minimum()) / range : 0;
}

QString ProgressBar::legend(double seconds) const {
    double part = done();
    if (part <= 0.02) return QString();
    if (legend_ == Percentage) {
        return QString::number(static_cast<int>(part * 100 + 1e-9)) + "%";
    }
    if (legend_ != Time) return QString();
    auto caption = [this](int i) { return captions_.value(i); };
    int left = static_cast<int>(seconds / part * (1 - part));
    QStringList parts;
    if (int minutes = left / 60) {
        parts << QString::number(minutes) + " " + caption(minutes == 1 ? 2 : 3);
    }
    if (int rest = left % 60) {
        parts << QString::number(rest) + " " + caption(rest == 1 ? 0 : 1);
    }
    return parts.isEmpty() ? QString() : parts.join(", ") + " " + caption(4);
}

void ProgressBar::paintEvent(QPaintEvent* event) {
    // As in OpenDCL, only a bar without the style of Windows has a legend, or
    // parts that do not touch each other.
    if (!plain_) {
        QProgressBar::paintEvent(event);
        return;
    }
    const int count = 18, gap = 2;
    QPainter painter(this);
    painter.fillRect(rect(), palette().window());
    bool vertical = orientation() == Qt::Vertical;
    double part = done();
    int length = vertical ? height() : width();
    int full = static_cast<int>(length * part);
    if (!smooth_) {
        double step = (length + gap) / static_cast<double>(count);
        full = static_cast<int>(static_cast<int>(part * count + 0.9) * step);
    }
    QRect filled = vertical ? QRect(0, height() - full, width(), full)
                            : QRect(0, 0, full, height());
    painter.fillRect(filled, palette().highlight());
    if (!smooth_) {
        for (int i = 1; i < count; ++i) {
            int at = i * (length + gap) / count - gap;
            painter.fillRect(vertical ? QRect(0, height() - at - gap, width(), gap)
                                      : QRect(at, 0, gap, height()),
                             palette().window());
        }
    }
    QString text = legend(started_.elapsed() / 1000.0);
    if (text.isEmpty()) return;
    QRect place = rect();
    for (bool inside : {true, false}) {
        painter.save();
        QRegion region(filled);
        painter.setClipRegion(inside ? region : QRegion(rect()) - region);
        painter.setPen(palette().color(inside ? QPalette::HighlightedText
                                              : QPalette::WindowText));
        if (vertical) {
            painter.translate(0, height());
            painter.rotate(-90);
            place = QRect(0, 0, height(), width());
        }
        painter.drawText(place, Qt::AlignCenter | Qt::TextSingleLine, text);
        painter.restore();
    }
}

// ---- Hyperlink --------------------------------------------------------------

Hyperlink::Hyperlink(QWidget* parent) : QWidget(parent) {
    setCursor(Qt::PointingHandCursor);
}

void Hyperlink::setText(const QString& text) {
    text_ = text;
    update();
}

void Hyperlink::paintEvent(QPaintEvent*) {
    QPainter painter(this);
    painter.setPen(palette().color(visited_ ? QPalette::LinkVisited
                                            : QPalette::WindowText));
    painter.drawText(rect(), Qt::AlignLeft | Qt::AlignTop | Qt::TextSingleLine,
                     text_);
}

void Hyperlink::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    QUrl url = QUrl::fromUserInput(link_, QDir::currentPath());
    if (link_.isEmpty() || !url.isValid() || !QDesktopServices::openUrl(url)) {
        QApplication::beep();
        return;
    }
    visited_ = true;
    update();
}

// ---- FormPane ---------------------------------------------------------------

namespace {
Sexp number(long long value) { return Sexp::makeInt(value); }
}

bool FormPane::isValueControl(const QString& type) {
    return type == "SLIDER" || type == "SCROLL-BAR" || type == "SPIN-BUTTON" ||
           type == "ANGLE-SLIDER" || type == "PROGRESS-BAR" ||
           type == "HYPERLINK";
}

void FormPane::makeValueControl(Control& control) {
    Control* self = &control;
    const QString& type = control.spec.type;
    auto valueChanged = [this, self](int value) {
        userChanged(*self, "Value", number(value));
    };
    auto scrolled = [this, self, valueChanged](int value) {
        valueChanged(value);
        userEvent(*self, "Scroll", {number(value)});
    };
    if (type == "SLIDER") {
        auto* slider = new Slider(this);
        control.widget = slider;
        slider->moved_ = scrolled;
        slider->released_ = [this, self](int value) {
            userEvent(*self, "ReleasedCapture", {number(value)});
        };
    } else if (type == "SCROLL-BAR") {
        auto* bar = new ScrollBar(this);
        control.widget = bar;
        bar->moved_ = scrolled;
        bar->ended_ = [this, self]() {
            userEvent(*self, "Scrolled", {number(self->spec.integer("Value"))});
        };
    } else if (type == "SPIN-BUTTON") {
        auto* button = new SpinButton(this);
        control.widget = button;
        button->step_ = [this, self, valueChanged](int by) {
            const OpenDclObject& spec = self->spec;
            long long least = spec.integer("MinValue", 1);
            long long most = spec.integer("MaxValue", 100);
            long long value = spec.integer("Value", 1) + by;
            bool wrap = spec.flag("AutoWrap");
            if (value < least) value = wrap ? most : least;
            else if (value > most) value = wrap ? least : most;
            valueChanged(static_cast<int>(value));
            userEvent(*self, "Changed", {number(value), number(by)});
        };
    } else if (type == "ANGLE-SLIDER") {
        auto* slider = new AngleSlider(this);
        control.widget = slider;
        slider->moved_ = scrolled;
    } else if (type == "PROGRESS-BAR") {
        control.widget = new ProgressBar(this);
    } else {
        control.widget = new Hyperlink(this);
    }
}

void FormPane::applyValueControl(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto integer = [&spec](const char* name, long long fallback) {
        return static_cast<int>(
            qBound(-2147483647LL, spec.integer(name, fallback), 2147483647LL));
    };
    bool range = key == "value" || key == "minvalue" || key == "maxvalue";
    bool vertical = spec.integer("Orientation") == 1;
    if (auto* slider = dynamic_cast<QAbstractSlider*>(control.widget)) {
        if (range) {
            slider->setRange(integer("MinValue", 1), integer("MaxValue", 100));
            slider->setValue(integer("Value", 1));
        } else if (key == "smallchange") {
            slider->setSingleStep(integer("SmallChange", 1));
        } else if (key == "largechange") {
            slider->setPageStep(integer("LargeChange", 5));
        }
    }
    if (auto* slider = dynamic_cast<Slider*>(control.widget)) {
        if (key == "orientation") slider->setVertical(vertical);
        else if (key == "showticks") {
            // on the right of a vertical one
            slider->setTickPosition(spec.flag("ShowTicks", true)
                                        ? QSlider::TicksBelow : QSlider::NoTicks);
        } else if (key == "tickfrequency") {
            slider->setTickInterval(qMax(1, integer("TickFrequency", 10)));
        }
    } else if (auto* bar = dynamic_cast<ScrollBar*>(control.widget)) {
        if (key == "orientation") {
            bar->setOrientation(vertical ? Qt::Vertical : Qt::Horizontal);
        }
    } else if (auto* button = dynamic_cast<SpinButton*>(control.widget)) {
        if (key == "orientation") button->setVertical(vertical);
    } else if (auto* angle = dynamic_cast<AngleSlider*>(control.widget)) {
        if (key == "value") angle->setValue(integer("Value", 0));
    } else if (auto* progress = dynamic_cast<ProgressBar*>(control.widget)) {
        if (range) {
            // QProgressBar shows nothing for a value that is out of its range
            int least = integer("MinValue", 1), most = integer("MaxValue", 100);
            progress->setRange(least, qMax(least + 1, most));
            progress->setValue(qBound(progress->minimum(), integer("Value", 10),
                                      progress->maximum()));
        } else if (key == "orientation") {
            progress->setOrientation(vertical ? Qt::Vertical : Qt::Horizontal);
        } else if (key == "smoothprogress") {
            progress->setSmooth(spec.flag("SmoothProgress"));
        } else if (key == "usevisualstyle") {
            progress->setPlain(!spec.flag("UseVisualStyle", true));
        } else if (key == "legendtype" || key.startsWith("caption")) {
            QStringList captions;
            const char* const names[][2] = {
                {"CaptionSecond", "second"}, {"CaptionSeconds", "seconds"},
                {"CaptionMinute", "minute"}, {"CaptionMinutes", "minutes"},
                {"CaptionRemaining", "remaining"}};
            for (const auto& name : names) {
                QString text = spec.text(name[0]);
                captions << (text.isEmpty() ? QString(name[1]) : text);
            }
            progress->setLegend(static_cast<ProgressBar::Legend>(
                                    qBound(0, integer("LegendType", 0), 2)),
                                captions);
        }
    } else if (auto* link = dynamic_cast<Hyperlink*>(control.widget)) {
        if (key == "caption") link->setText(spec.text("Caption"));
        else if (key == "hyperlink") link->setLink(spec.text("Hyperlink"));
    }
}

Sexp FormPane::callValueControl(Control& control, const QString& name,
                                const SexpList& arguments) {
    auto* progress = dynamic_cast<ProgressBar*>(control.widget);
    if (progress && name == "reset") {
        progress->restart();
        return Sexp::makeBool(true);
    }
    if (progress && name == "setpos") {
        long long least = progress->minimum(), most = progress->maximum();
        progress->setValue(static_cast<int>(
            qBound(least, static_cast<long long>(arguments.at(0).asInt()), most)));
        return Sexp::makeBool(true);
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
