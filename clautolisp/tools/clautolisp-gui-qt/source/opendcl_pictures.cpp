#include "opendcl_pictures.hpp"
#include "opendcl_views.hpp"
#include "opendcl_form.hpp"

#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QStyleOptionButton>
#include <QStylePainter>

#include <cmath>
#include <stdexcept>

namespace clautolisp {

namespace {

// ---- The edges of Windows ---------------------------------------------------

enum Edge {
    RaisedOuter = 1, SunkenOuter = 2, RaisedInner = 4, SunkenInner = 8,
    Raised = RaisedOuter | RaisedInner, Sunken = SunkenOuter | SunkenInner,
    Etched = SunkenOuter | RaisedInner, Bump = RaisedOuter | SunkenInner
};

void paintEdge(QPainter& painter, QRect place, int edge,
               const QPalette& palette) {
    auto line = [&](QPalette::ColorRole topLeft, QPalette::ColorRole other) {
        if (place.width() <= 0 || place.height() <= 0) return;
        painter.fillRect(place.left(), place.top(), place.width(), 1,
                         palette.color(topLeft));
        painter.fillRect(place.left(), place.top(), 1, place.height(),
                         palette.color(topLeft));
        painter.fillRect(place.left(), place.bottom(), place.width(), 1,
                         palette.color(other));
        painter.fillRect(place.right(), place.top(), 1, place.height(),
                         palette.color(other));
        place.adjust(1, 1, -1, -1);
    };
    if (edge & RaisedOuter) line(QPalette::Midlight, QPalette::Shadow);
    if (edge & SunkenOuter) line(QPalette::Dark, QPalette::Light);
    if (edge & RaisedInner) line(QPalette::Light, QPalette::Dark);
    if (edge & SunkenInner) line(QPalette::Shadow, QPalette::Midlight);
}

void paintFocus(QPainter& painter, const QRect& place) {
    painter.save();
    painter.setPen(QPen(Qt::black, 1, Qt::DotLine));
    painter.setBrush(Qt::NoBrush);
    painter.drawRect(place.adjusted(0, 0, -1, -1));
    painter.restore();
}

// ---- The images that OpenDCL has for graphic buttons ------------------------

QImage arrow(const std::function<void(QPainter&)>& more) {
    QImage image(20, 20, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    more(painter);
    QPainterPath path;
    path.addPolygon(QPolygonF({{8, 6}, {8, 17}, {10.6, 14.6}, {12.4, 18.6},
                               {14.2, 17.8}, {12.4, 13.9}, {16, 13.9}, {8, 6}}));
    painter.setPen(QPen(Qt::black, 1));
    painter.setBrush(Qt::white);
    painter.drawPath(path);
    painter.end();
    return image;
}

const QImage& ownImage(int style) {
    static const QImage pick = arrow([](QPainter& painter) {
        painter.setPen(QPen(QColor(0, 90, 200), 1.5));
        painter.drawLine(2, 6, 13, 6);
        painter.drawLine(8, 1, 8, 12);
    });
    static const QImage select = arrow([](QPainter& painter) {
        painter.setPen(QPen(QColor(0, 90, 200), 1, Qt::DashLine));
        painter.drawRect(QRectF(1.5, 1.5, 15, 10));
    });
    static const QImage filter = [] {
        QImage image(20, 20, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
        QPainter painter(&image);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(QPen(Qt::black, 1));
        painter.setBrush(QColor(240, 200, 80));
        painter.drawPolygon(QPolygonF({{2, 3}, {18, 3}, {12, 10}, {12, 18},
                                       {8, 15}, {8, 10}}));
        painter.end();
        return image;
    }();
    return style == 2 ? pick : style == 3 ? select : filter;
}

} // namespace

// ---- GraphicButton ----------------------------------------------------------

GraphicButton::GraphicButton(QWidget* parent) : QPushButton(parent) {
    setAutoDefault(false);
    // OpenDCL gives it the colours of a label
    setBackgroundRole(QPalette::Window);
    setForegroundRole(QPalette::WindowText);
}

void GraphicButton::enterEvent(QEnterEvent* event) {
    QPushButton::enterEvent(event);
    update();
}

void GraphicButton::leaveEvent(QEvent* event) {
    QPushButton::leaveEvent(event);
    update();
}

void GraphicButton::paintEvent(QPaintEvent*) {
    QStylePainter painter(this);
    bool down = isDown();
    bool over = isEnabled() && underMouse();
    if (style == 6) {
        QStyleOptionButton option;
        initStyleOption(&option);
        painter.drawControl(QStyle::CE_PushButtonBevel, option);
    } else if (style == 1) {
        if (down || over) {
            paintEdge(painter, rect(), down ? SunkenOuter : RaisedInner,
                      palette());
        }
    } else if (style != 5) {
        paintEdge(painter, rect(), down ? Sunken : Raised, palette());
    }
    QImage image = style >= 2 && style <= 4 ? ownImage(style)
                   : over && !mouseOver.isNull() ? mouseOver.seeThrough
                                                 : picture.seeThrough;
    if (!isEnabled() && !image.isNull()) image = greyed(image, palette());
    QRect inside = rect();
    if (down && style != 5) inside.translate(1, 1);
    if (!image.isNull()) {
        // the caption, if any, is beside the image
        int left = text().isEmpty() ? (inside.width() - image.width()) / 2 : 4;
        painter.drawImage(inside.left() + left,
                          inside.top() + (inside.height() - image.height()) / 2,
                          image);
        if (!text().isEmpty()) inside.adjust(left + image.width(), 0, 0, 0);
    }
    painter.drawItemText(inside, Qt::AlignCenter | Qt::TextShowMnemonic,
                         palette(), isEnabled(), text(), QPalette::WindowText);
    if (hasFocus() && style != 5) {
        paintFocus(painter, rect().adjusted(3, 3, -3, -3));
    }
}

// ---- PictureBox -------------------------------------------------------------

PictureBox::PictureBox(QWidget* parent) : QFrame(parent) {
    setFocusPolicy(Qt::StrongFocus);
    setMouseTracking(true);
}

void PictureBox::setPicture(const OpenDclPicture& picture) {
    picture_ = picture;
    stored_.reset();
    paintAgain();
}

bool PictureBox::load(const QString& file, bool stretch) {
    stored_.reset();
    stretch_ = stretch;
    if (!file.isEmpty()) picture_ = readPicture(file);
    paintAgain();
    return file.isEmpty() || !picture_.isNull();
}

void PictureBox::paintAgain() {
    QSize size = contentsRect().size().expandedTo(QSize(1, 1));
    canvas_ = QPixmap(size * devicePixelRatio());
    canvas_.setDevicePixelRatio(devicePixelRatio());
    canvas_.fill(Qt::transparent);      // the background is that of the widget
    QPainter painter(&canvas_);
    if (stored_) {
        painter.drawPixmap(0, 0, *stored_);
    } else if (!picture_.isNull()) {
        QImage image = isEnabled() ? picture_.seeThrough
                                   : greyed(picture_.seeThrough, palette());
        QSize shown = image.size();
        if (stretch_) shown.scale(size, Qt::KeepAspectRatio);
        QRect place(QPoint((size.width() - shown.width()) / 2,
                           (size.height() - shown.height()) / 2), shown);
        painter.drawImage(place, image);
    }
    painter.end();
    update();
    if (isVisible() && painted) painted();
}

void PictureBox::paintEvent(QPaintEvent* event) {
    QFrame::paintEvent(event);
    QPainter painter(this);
    painter.setClipRect(contentsRect());
    painter.drawPixmap(contentsRect().topLeft(), canvas_);
}

void PictureBox::showEvent(QShowEvent* event) {
    QFrame::showEvent(event);
    paintAgain();
}

void PictureBox::resizeEvent(QResizeEvent* event) {
    QFrame::resizeEvent(event);
    paintAgain();
}

void PictureBox::changeEvent(QEvent* event) {
    QFrame::changeEvent(event);
    if (event->type() == QEvent::EnabledChange) paintAgain();
}

void PictureBox::focusInEvent(QFocusEvent* event) {
    QFrame::focusInEvent(event);
    if (paintsForFocus) paintAgain();
}

void PictureBox::focusOutEvent(QFocusEvent* event) {
    QFrame::focusOutEvent(event);
    if (paintsForFocus && isVisible()) paintAgain();
}

void PictureBox::draw(const Sexp& drawing, const OpenDclPictures& pictures) {
    // Only what can be seen: the next painting would remove it anyway.
    if (!isVisible()) return;
    const SexpList& items = drawing.asList();
    if (items.empty() || items[0].type() != Sexp::Type::Keyword) {
        throw std::runtime_error("A drawing is a list with a keyword.");
    }
    const std::string& kind = items[0].asKeyword();
    static const Sexp none;
    auto item = [&items](size_t i) -> const Sexp& {
        return i < items.size() ? items[i] : none;
    };
    auto number = [&item](size_t i) {
        return static_cast<int>(qBound(-32767LL, item(i).asInt(), 32767LL));
    };
    // An OpenDCL colour, or (RED GREEN BLUE); invalid when it is transparent.
    auto color = [this, &item](size_t i) {
        const SexpList& parts = item(i).asList();
        if (parts.size() == 3) {
            return QColor(int(parts[0].asInt() & 255),
                          int(parts[1].asInt() & 255),
                          int(parts[2].asInt() & 255));
        }
        return openDclColor(item(i).asInt(), palette());
    };
    int x = number(1), y = number(2);

    if (kind == "REFRESH") {
        paintAgain();
        return;
    }
    if (kind == "STORE") {
        store();
        return;
    }
    QPainter painter(&canvas_);
    painter.setFont(font());
    if (kind == "LINE") {
        painter.setPen(color(5));
        painter.drawLine(x, y, number(3), number(4));
    } else if (kind == "POINT") {
        painter.fillRect(x, y, 1, 1, color(3));
    } else if (kind == "ARC") {
        // It goes counterclockwise from the direction of a point to that of
        // another, all the way round when they are the same.
        int radius = qAbs(number(3));
        auto angle = [&](size_t i) {
            return static_cast<int>(std::lround(
                std::atan2(double(y - number(i + 1)), double(number(i) - x)) *
                180 * 16 / M_PI));
        };
        int start = angle(4), span = angle(6) - start;
        if (span <= 0) span += 360 * 16;
        painter.setPen(color(8));
        painter.drawArc(x - radius, y - radius, qMax(0, 2 * radius - 1),
                        qMax(0, 2 * radius - 1), start, span);
    } else if (kind == "CIRCLE") {
        painter.setPen(color(5));
        painter.drawEllipse(x, y, number(3), number(4));
    } else if (kind == "EDGE") {
        // QFrame has a Raised and a Sunken of its own
        static const int edges[] = {RaisedOuter, SunkenOuter, RaisedInner,
                                    SunkenInner, Edge::Raised, Edge::Sunken,
                                    Etched, Bump};
        int edge = number(5);
        paintEdge(painter, QRect(x, y, number(3) + 1, number(4) + 1),
                  edges[edge >= 1 && edge <= 8 ? edge - 1 : 0], palette());
    } else if (kind == "FOCUS-RECT") {
        paintFocus(painter, QRect(x, y, number(3) + 1, number(4) + 1));
    } else if (kind == "HATCH") {
        static const Qt::BrushStyle patterns[] = {
            Qt::HorPattern, Qt::VerPattern, Qt::FDiagPattern, Qt::BDiagPattern,
            Qt::CrossPattern, Qt::DiagCrossPattern};
        QRect place(x, y, number(3) + 1, number(4) + 1);
        painter.fillRect(place, Qt::white);
        int pattern = number(6);
        if (pattern >= 0 && pattern <= 5) {
            painter.fillRect(place, QBrush(color(5), patterns[pattern]));
        }
    } else if (kind == "RECT") {
        painter.setPen(color(5));
        painter.drawRect(x, y, number(3), number(4));
    } else if (kind == "SOLID-RECT") {
        painter.fillRect(x, y, number(3), number(4), color(5));
    } else if (kind == "TEXT") {
        // x y colour background text justification disabled
        QString text = decodeText(item(5));
        QString side = decodeText(item(6));
        QFontMetrics metrics = painter.fontMetrics();
        int width = metrics.horizontalAdvance(text);
        if (side.endsWith('C')) x -= width / 2;
        else if (side.endsWith('R')) x -= width;
        if (side.startsWith('B')) y -= metrics.ascent();    // the base line
        QRect place(x, y, width, metrics.height());
        if (isTrue(item(7))) {
            painter.setPen(palette().color(QPalette::Light));
            painter.drawText(place.translated(1, 1), Qt::TextDontClip, text);
            painter.setPen(palette().color(QPalette::Dark));
        } else {
            QColor back = item(4).type() == Sexp::Type::Nil ? QColor(Qt::white)
                                                            : color(4);
            if (back.isValid()) painter.fillRect(place, back);
            painter.setPen(color(3));
        }
        painter.drawText(place, Qt::TextDontClip, text);
    } else if (kind == "WRAPPED-TEXT") {
        // x y width colour background text justification
        QString text = decodeText(item(6));
        QString side = decodeText(item(7));
        int flags = int(Qt::TextWordWrap) | int(Qt::TextShowMnemonic) |
                    int(side == "C" ? Qt::AlignHCenter
                        : side == "R" ? Qt::AlignRight : Qt::AlignLeft);
        QRect place(x, y, number(3) + 1, qMax(0, height() - y));
        QColor back = item(5).type() == Sexp::Type::Nil ? QColor(Qt::white)
                                                        : color(5);
        painter.setClipRect(place);
        if (back.isValid()) {
            painter.fillRect(painter.boundingRect(place, flags, text), back);
        }
        painter.setPen(color(4));
        painter.drawText(place, flags, text);
    } else if (kind == "PICTURE") {
        // x y picture enabled transparent
        const OpenDclPicture picture = pictures.value(item(3).asInt());
        QImage image = isTrue(item(5)) ? picture.seeThrough : picture.plain;
        if (!isTrue(item(4)) && !image.isNull()) {
            image = greyed(picture.seeThrough, palette());
        }
        painter.drawImage(x, y, image);
    } else {
        throw std::runtime_error("The drawing " + kind + " is not known here.");
    }
    painter.end();
    update();
}

// ---- Splitter ---------------------------------------------------------------

void Splitter::paintEvent(QPaintEvent*) {
    static const int edges[] = {Raised, 0, Etched, 0, Sunken, Bump};
    QPainter painter(this);
    painter.fillRect(rect(), palette().color(QPalette::Button));
    if (style == 1) {                   // two bars
        QRect bar = isVertical() ? QRect(0, 0, 3, height())
                                 : QRect(0, 0, width(), 3);
        paintEdge(painter, bar, RaisedInner, palette());
        bar.translate(isVertical() ? 3 : 0, isVertical() ? 0 : 3);
        paintEdge(painter, bar, RaisedInner, palette());
    } else if (style >= 0 && style <= 5) {
        paintEdge(painter, rect(), edges[style], palette());
    }
}

void Splitter::resizeEvent(QResizeEvent* event) {
    QWidget::resizeEvent(event);
    setCursor(isVertical() ? Qt::SplitHCursor : Qt::SplitVCursor);
}

void Splitter::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    dragging_ = !pressed || pressed();
    start_ = event->position().toPoint();
}

void Splitter::mouseMoveEvent(QMouseEvent* event) {
    if (!dragging_ || !dragged) return;
    QPoint corner = mapToParent(event->position().toPoint() - start_);
    dragged(isVertical() ? corner.x() : corner.y());
}

void Splitter::mouseReleaseEvent(QMouseEvent*) { dragging_ = false; }

// ---- FormPane: making them --------------------------------------------------

void FormPane::makePictureControl(Control& control) {
    Control* self = &control;
    const QString& type = control.spec.type;
    if (type == "GRAPHIC-BUTTON") {
        auto* button = new GraphicButton(this);
        connect(button, &QPushButton::clicked, this,
                [this, self]() { userEvent(*self, "Clicked"); });
        control.widget = button;
    } else if (type == "PICTURE-BOX") {
        auto* box = new PictureBox(this);
        box->paintsForFocus = !control.spec.eventName("Paint").isEmpty();
        box->painted = [this, self, box]() {
            userEvent(*self, "Paint", {Sexp::makeBool(box->hasFocus())});
        };
        // OpenDCL makes it a button only if it has something to do.
        bool idle = control.spec.text("ToolTipTitle").isEmpty() &&
                    control.spec.text("ToolTipMainText").isEmpty();
        for (const QString& event : control.spec.events) {
            if (event != "Paint") idle = false;
        }
        box->setAttribute(Qt::WA_TransparentForMouseEvents, idle);
        control.widget = box;
    } else {                            // SPLITTER
        auto* splitter = new Splitter(this);
        splitter->pressed = [this, self]() {
            userEvent(*self, "Clicked");
            return self->spec.eventName("Clicked").isEmpty();
        };
        splitter->dragged = [this, self, splitter](int position) {
            setGeometryProperty(*self, splitter->isVertical() ? "Left" : "Top",
                                position);
        };
        control.widget = splitter;
    }
}

// ---- FormPane: from the program ---------------------------------------------

void FormPane::applyPicture(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* button = dynamic_cast<GraphicButton*>(control.widget);
    auto* box = dynamic_cast<PictureBox*>(control.widget);
    auto* splitter = dynamic_cast<Splitter*>(control.widget);
    if (key == "picture" && box) {
        box->setPicture(pictures_.value(spec.integer("Picture", -1)));
    } else if (splitter && key == "edgestyle") {
        splitter->style = static_cast<int>(spec.integer("EdgeStyle"));
        splitter->update();
    } else if (button) {
        if (key == "picture") {
            button->picture = pictures_.value(spec.integer("Picture", -1));
        } else if (key == "mouseoverpicture") {
            button->mouseOver =
                pictures_.value(spec.integer("MouseOverPicture", -1));
        } else if (key == "graphicbuttonstyle") {
            button->style = static_cast<int>(spec.integer("GraphicButtonStyle"));
        }
        button->update();
    }
}

// The size a picture box takes from its picture, or an invalid one.
QSize FormPane::automaticSize(const Control& control) const {
    if (control.spec.type != "PICTURE-BOX" || !control.spec.flag("AutoSize")) {
        return QSize();
    }
    QSize size = pictures_.value(control.spec.integer("Picture", -1)).plain.size();
    static const int borders[] = {0, 4, 2};
    int border = borders[qBound(0LL, control.spec.integer("BorderStyle"), 2LL)];
    return size.isEmpty() ? QSize() : size + QSize(border, border);
}

void FormPane::draw(long long cid, const SexpList& drawings) {
    Control* control = find(cid);
    auto* view = control ? dynamic_cast<CadView*>(control->widget) : nullptr;
    if (view && control->spec.type != "HATCH") {
        for (const Sexp& drawing : drawings) view->draw(drawing);
        return;
    }
    auto* box = control ? dynamic_cast<PictureBox*>(control->widget) : nullptr;
    if (!box) throw std::runtime_error("Nothing can be drawn in this.");
    for (const Sexp& drawing : drawings) box->draw(drawing, pictures_);
}

// ---- FormPane: from the user ------------------------------------------------

// What Windows calls the state of the buttons and of the keys Shift and Control.
Sexp flagsOf(Qt::MouseButtons buttons, Qt::KeyboardModifiers modifiers) {
    int flags = 0;
    if (buttons & Qt::LeftButton) flags |= 1;
    if (buttons & Qt::RightButton) flags |= 2;
    if (modifiers & Qt::ShiftModifier) flags |= 4;
    if (modifiers & Qt::ControlModifier) flags |= 8;
    if (buttons & Qt::MiddleButton) flags |= 16;
    return Sexp::makeInt(flags);
}

int buttonNumber(Qt::MouseButton button) {
    return button == Qt::LeftButton ? 1 : button == Qt::RightButton ? 2
           : button == Qt::MiddleButton ? 4 : 0;
}

namespace {

// The code Windows has for a key, 0 if unknown. OpenDCL gives it to the handler
// as a character: "A" for a and A, "%" for the left arrow.
int windowsKey(const QKeyEvent& event) {
#ifdef Q_OS_WIN
    return static_cast<int>(event.nativeVirtualKey());
#else
    static const QHash<int, int> codes = {
        {Qt::Key_Backspace, 8}, {Qt::Key_Tab, 9}, {Qt::Key_Backtab, 9},
        {Qt::Key_Return, 13}, {Qt::Key_Enter, 13}, {Qt::Key_Shift, 16},
        {Qt::Key_Control, 17}, {Qt::Key_Alt, 18}, {Qt::Key_Escape, 27},
        {Qt::Key_PageUp, 33}, {Qt::Key_PageDown, 34}, {Qt::Key_End, 35},
        {Qt::Key_Home, 36}, {Qt::Key_Left, 37}, {Qt::Key_Up, 38},
        {Qt::Key_Right, 39}, {Qt::Key_Down, 40}, {Qt::Key_Insert, 45},
        {Qt::Key_Delete, 46}, {Qt::Key_Semicolon, 0xBA}, {Qt::Key_Equal, 0xBB},
        {Qt::Key_Comma, 0xBC}, {Qt::Key_Minus, 0xBD}, {Qt::Key_Period, 0xBE},
        {Qt::Key_Slash, 0xBF}, {Qt::Key_QuoteLeft, 0xC0},
        {Qt::Key_BracketLeft, 0xDB}, {Qt::Key_Backslash, 0xDC},
        {Qt::Key_BracketRight, 0xDD}, {Qt::Key_Apostrophe, 0xDE}};
    int key = event.key();
    if (key >= Qt::Key_0 && key <= Qt::Key_9) {
        return event.modifiers() & Qt::KeypadModifier ? key - Qt::Key_0 + 96
                                                      : key;
    }
    if ((key >= Qt::Key_A && key <= Qt::Key_Z) || key == Qt::Key_Space) {
        return key;
    }
    if (key >= Qt::Key_F1 && key <= Qt::Key_F24) return key - Qt::Key_F1 + 112;
    return codes.value(key);
#endif
}

} // namespace

bool FormPane::handled(Control& control, const QString& event,
                       SexpList arguments) {
    if (control.spec.eventName(event).isEmpty()) return false;
    userEvent(control, event, std::move(arguments));
    return true;
}

bool FormPane::keyHandled(Control& control, const QKeyEvent& what) {
    bool down = what.type() == QEvent::KeyPress;
    int key = windowsKey(what);
    if (!key || (!down && what.isAutoRepeat())) return false;
    // the bits of Windows: Alt, already down, released
    int flags = static_cast<int>(what.nativeScanCode() & 0x1ff);
#ifndef Q_OS_WIN
    flags = 0;
#endif
    if (what.modifiers() & Qt::AltModifier) flags |= 1 << 13;
    if (!down || what.isAutoRepeat()) flags |= 1 << 14;
    if (!down) flags |= 1 << 15;
    return handled(control, down ? "KeyDown" : "KeyUp",
                   {Sexp::makeString(QString(QChar(key)).toStdString()),
                    Sexp::makeInt(what.count()), Sexp::makeInt(flags)});
}

SexpList FormPane::mouseArguments(const Control& control,
                                  const QMouseEvent& event) {
    QPoint at = event.position().toPoint() -
                control.widget->contentsRect().topLeft();
    return {Sexp::makeInt(buttonNumber(event.button())),
            flagsOf(event.buttons(), event.modifiers()),
            Sexp::makeInt(at.x()), Sexp::makeInt(at.y())};
}

bool FormPane::wheelHandled(Control& control, const QWheelEvent& event) {
    // flags distance x y, which are those of the screen
    QPoint at = event.globalPosition().toPoint();
    return handled(control, "MouseWheel",
                   {flagsOf(event.buttons(), event.modifiers()),
                    Sexp::makeInt(event.angleDelta().y()),
                    Sexp::makeInt(at.x()), Sexp::makeInt(at.y())});
}

bool FormPane::pictureBoxEvent(Control& control, QEvent* event) {
    switch (event->type()) {
        case QEvent::MouseButtonPress: {
            auto* what = static_cast<QMouseEvent*>(event);
            if (!buttonNumber(what->button())) return false;
            bool taken = handled(control, "MouseDown", mouseArguments(control, *what));
            // a handler of MouseDown leaves no click
            if (what->button() == Qt::LeftButton) control.pressed = !taken;
            return true;
        }
        case QEvent::MouseButtonRelease: {
            auto* what = static_cast<QMouseEvent*>(event);
            if (!buttonNumber(what->button())) return false;
            bool pressed = what->button() == Qt::LeftButton &&
                           std::exchange(control.pressed, false);
            if (handled(control, "MouseUp", mouseArguments(control, *what))) return true;
            if (what->button() == Qt::RightButton) {
                userEvent(control, "RightClick");
            } else if (pressed && control.widget->rect().contains(
                                      what->position().toPoint())) {
                userEvent(control, "Clicked");
            }
            return true;
        }
        case QEvent::MouseButtonDblClick: {
            auto* what = static_cast<QMouseEvent*>(event);
            if (!buttonNumber(what->button())) return false;
            if (handled(control, "MouseDblClick", mouseArguments(control, *what))) return true;
            if (what->button() == Qt::LeftButton) {
                handled(control, "DblClicked") || handled(control, "Clicked");
            } else if (what->button() == Qt::RightButton) {
                handled(control, "RightDblClick") ||
                    handled(control, "RightClick");
            }
            return true;
        }
        case QEvent::Enter: userEvent(control, "MouseEntered"); return false;
        case QEvent::Leave: userEvent(control, "MouseMovedOff"); return false;
        case QEvent::Wheel:
            return wheelHandled(control, *static_cast<QWheelEvent*>(event));
        case QEvent::KeyPress:
        case QEvent::KeyRelease: {
            auto* what = static_cast<QKeyEvent*>(event);
            bool down = event->type() == QEvent::KeyPress;
            if (!down && what->isAutoRepeat()) return true;
            bool taken = keyHandled(control, *what);
            bool enter = what->key() == Qt::Key_Return ||
                         what->key() == Qt::Key_Enter;
            if ((down && enter) || (!down && what->key() == Qt::Key_Space)) {
                taken = handled(control, "Clicked") || taken;
            }
            return taken;
        }
        default: return false;
    }
}

void FormPane::mouseMoved(Control& control, const QMouseEvent& event) {
    QPoint at = event.position().toPoint();
    if (control.spec.type == "PICTURE-BOX" || isCadView(control.spec.type)) {
        at -= control.widget->contentsRect().topLeft();
    }
    userEvent(control, "MouseMove",
              {flagsOf(event.buttons(), event.modifiers()),
               Sexp::makeInt(at.x()), Sexp::makeInt(at.y())});
}

// ---- FormPane: functions ----------------------------------------------------

Sexp FormPane::callPictureBox(Control& control, const QString& name,
                              const SexpList& arguments) {
    auto* box = static_cast<PictureBox*>(control.widget);
    if (name == "gettextextent" && arguments.size() == 1) {
        QFontMetrics metrics(box->font());
        return Sexp::makeList(
            {Sexp::makeInt(metrics.horizontalAdvance(decodeText(arguments[0]))),
             Sexp::makeInt(metrics.height())});
    }
    if (name == "loadpicturefile" && arguments.size() == 2) {
        return box->load(decodeText(arguments[0]), isTrue(arguments[1]))
            ? Sexp::makeBool(true) : Sexp::makeNil();
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
