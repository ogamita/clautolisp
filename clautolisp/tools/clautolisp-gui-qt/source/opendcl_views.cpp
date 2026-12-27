// The OpenDCL controls that show what a CAD draws: slides, hatch patterns, blocks.

#include "dwg_preview.hpp"
#include "opendcl_blocks.hpp"
#include "opendcl_form.hpp"
#include "opendcl_views.hpp"

#include <QMouseEvent>
#include <QPainter>
#include <QStyle>
#include <QStyleOptionFocusRect>
#include <QtMath>

#include <cmath>
#include <stdexcept>
#include <utility>

namespace clautolisp {

namespace {

int whole(const SexpList& items, size_t i) {
    return i < items.size() && items[i].type() == Sexp::Type::Integer
        ? static_cast<int>(qBound(-32767LL,
                                  static_cast<long long>(items[i].asInt()),
                                  32767LL))
        : 0;
}

double real(const SexpList& items, size_t i) {
    if (i >= items.size()) return 0;
    double value = items[i].type() == Sexp::Type::Integer
        ? static_cast<double>(items[i].asInt())
        : items[i].type() == Sexp::Type::Double ? items[i].asDouble() : 0;
    return std::isfinite(value) ? value : 0;
}

} // namespace

// ---- CadView ----------------------------------------------------------------

CadView::CadView(QWidget* parent) : QFrame(parent) {
    setFocusPolicy(Qt::StrongFocus);
}

void CadView::setHighlight(const QColor& color) {
    highlight_ = color;
    update();
}

QColor CadView::color(long long number) const {
    if (number == 7 || number == 256) {
        return isDark(palette().color(QPalette::Window)) ? Qt::white : Qt::black;
    }
    return openDclColor(number, palette());
}

void CadView::paintEvent(QPaintEvent* event) {
    QFrame::paintEvent(event);
    QPainter painter(this);
    painter.setClipRect(contentsRect());
    painter.save();
    paintContents(painter);
    painter.restore();
    if (highlight_.isValid()) {
        painter.setPen(highlight_);
        painter.drawRect(contentsRect().adjusted(1, 1, -2, -2));
    }
    if (hasFocus()) {
        QStyleOptionFocusRect option;
        option.initFrom(this);
        option.rect = contentsRect().adjusted(2, 2, -2, -2);
        option.backgroundColor = palette().color(QPalette::Window);
        style()->drawPrimitive(QStyle::PE_FrameFocusRect, &option, &painter,
                               this);
    }
}

// A number, or (RED GREEN BLUE); invalid when there is none.
QColor CadView::colorAt(const SexpList& items, size_t i) const {
    if (i >= items.size()) return QColor();
    const Sexp& item = items[i];
    if (item.type() == Sexp::Type::List && item.asList().size() == 3) {
        const SexpList& parts = item.asList();
        return QColor(whole(parts, 0) & 255, whole(parts, 1) & 255,
                      whole(parts, 2) & 255);
    }
    return item.type() == Sexp::Type::Integer ? color(item.asInt()) : QColor();
}

void CadView::draw(const Sexp& drawing) {
    const SexpList& items = drawing.asList();
    if (items.empty() || items[0].type() != Sexp::Type::Keyword) {
        throw std::runtime_error("A drawing is a list with a keyword.");
    }
    if (items[0].asKeyword() != "HIGHLIGHT") {
        throw std::runtime_error("The drawing " + items[0].asKeyword() +
                                 " is not known here.");
    }
    setHighlight(colorAt(items, 1));
}

void CadView::showEvent(QShowEvent* event) {
    QFrame::showEvent(event);
    if (painted) painted();
}

void CadView::focusInEvent(QFocusEvent* event) {
    QFrame::focusInEvent(event);
    if (painted) painted();
}

void CadView::focusOutEvent(QFocusEvent* event) {
    QFrame::focusOutEvent(event);
    if (painted && isVisible()) painted();
}

// ---- SlideView --------------------------------------------------------------

void SlideView::ready() {
    QSize size = contentsRect().size().expandedTo(QSize(1, 1)) *
                 devicePixelRatio();
    if (canvas_.size() == size) return;
    canvas_ = QPixmap(size);
    canvas_.setDevicePixelRatio(devicePixelRatio());
    canvas_.fill(Qt::transparent);
    if (!slide_) return;
    QPainter painter(&canvas_);
    slide_->draw(painter, slide_->fit(QRect(QPoint(0, 0), contentsRect().size())),
                 [this](int number) { return color(number); });
}

void SlideView::paintAgain() {
    canvas_ = QPixmap();
    ready();
    update();
    if (isVisible() && painted) painted();
}

bool SlideView::load(const QString& file, const QString& name) {
    slide_ = Slide::read(file, name);
    paintAgain();
    return slide_.has_value();
}

void SlideView::clear() {
    slide_.reset();
    setHighlight(QColor());
    paintAgain();
}

void SlideView::draw(const Sexp& drawing) {
    const SexpList& items = drawing.asList();
    const std::string kind =
        !items.empty() && items[0].type() == Sexp::Type::Keyword
            ? items[0].asKeyword() : std::string();
    if (kind != "LINE" && kind != "SOLID-RECT" && kind != "SLIDE") {
        CadView::draw(drawing);
        return;
    }
    ready();
    QPainter painter(&canvas_);
    QRect place(whole(items, 1), whole(items, 2), whole(items, 3),
                whole(items, 4));
    if (kind == "LINE") {
        painter.setPen(colorAt(items, 5));
        painter.drawLine(whole(items, 1), whole(items, 2), whole(items, 3),
                         whole(items, 4));
    } else if (kind == "SOLID-RECT") {
        painter.fillRect(place, colorAt(items, 5));
    } else {
        QString file = items.size() > 5 ? decodeText(items[5]) : QString();
        QString name = items.size() > 6 ? decodeText(items[6]) : QString();
        if (auto slide = Slide::read(file, name)) {
            slide->draw(painter, place,
                        [this](int number) { return color(number); });
        }
    }
    painter.end();
    update();
}

void SlideView::paintContents(QPainter& painter) {
    ready();
    painter.drawPixmap(contentsRect().topLeft(), canvas_);
}

void SlideView::resizeEvent(QResizeEvent* event) {
    CadView::resizeEvent(event);
    // Qt also says the size when it shows the window, though it is the same: what
    // the program has drawn before stays.
    if (canvas_.deviceIndependentSize() != contentsRect().size()) paintAgain();
}

void SlideView::changeEvent(QEvent* event) {
    CadView::changeEvent(event);
    // colour 7 depends on the background
    if (event->type() == QEvent::PaletteChange) paintAgain();
}

// ---- DwgPreviewView ----------------------------------------------------------

void DwgPreviewView::setFile(const QString& file) {
    preview_ = file.isEmpty() ? QImage() : dwgPreview(file);
    setHighlight(QColor());
    if (isVisible() && painted) painted();
}

void DwgPreviewView::paintContents(QPainter& painter) {
    drawPreview(painter, contentsRect(), preview_,
                palette().color(QPalette::Window));
}

void DwgPreviewView::resizeEvent(QResizeEvent* event) {
    CadView::resizeEvent(event);
    if (isVisible() && painted && event->oldSize() != event->size()) painted();
}

// ---- HatchView --------------------------------------------------------------

void HatchView::setPattern(bool solid, std::vector<Lines> lines) {
    solid_ = solid;
    lines_ = std::move(lines);
    update();
}

void HatchView::paintContents(QPainter& painter) {
    QColor ink = palette().color(QPalette::WindowText);
    if (solid_) {
        painter.fillRect(contentsRect(), ink);
        return;
    }
    painter.setPen(ink);
    // the origin of the pattern is in the middle, a unit is a pixel
    painter.translate(QRectF(contentsRect()).center());
    for (const Lines& lines : lines_) paintLines(painter, lines);
}

void HatchView::paintLines(QPainter& painter, const Lines& lines) {
    if (!(scale > 0)) return;
    const double far = std::hypot(width(), height()) / 2 + 1;
    const double angle = qDegreesToRadians(lines.angle);
    const double c = std::cos(angle), s = std::sin(angle);
    // in the axes of the lines
    const double x = scale * (lines.x * c + lines.y * s);
    const double y = scale * (lines.y * c - lines.x * s);
    const double along = scale * lines.along, beside = scale * lines.beside;
    auto point = [c, s](double u, double v) {
        return QPointF(u * c - v * s, -(u * s + v * c));
    };
    double period = 0;
    for (double dash : lines.dashes) period += std::abs(dash) * scale;
    int first = 0, last = 0;
    const double spacing = std::abs(beside);
    if (spacing >= 0.5) {
        double one = (-far - y) / beside, other = (far - y) / beside;
        first = static_cast<int>(std::ceil(qBound(-1e6, qMin(one, other), 1e6)));
        last = static_cast<int>(std::floor(qBound(-1e6, qMax(one, other), 1e6)));
        if (last - first > 10000) return;       // cannot be: far is a few pixels
    } else if (spacing > 0) {           // too close to be seen apart
        painter.fillRect(QRectF(-far, -far, 2 * far, 2 * far), painter.pen().color());
        return;
    }
    for (int i = first; i <= last; ++i) {
        double v = y + i * beside;
        if (period < 0.5) {             // no dashes, or too small ones
            painter.drawLine(point(-far, v), point(far, v));
            continue;
        }
        double start = std::fmod(x + i * along + far, period);
        if (start > 0) start -= period;
        for (double u = start - far; u <= far;) {
            for (double dash : lines.dashes) {
                double length = std::abs(dash) * scale;
                if (dash > 0) painter.drawLine(point(u, v), point(u + length, v));
                else if (dash == 0) painter.drawPoint(point(u, v));
                u += length;
            }
        }
    }
}

// ---- FormPane ---------------------------------------------------------------

bool FormPane::isCadView(const QString& type) {
    return type == "SLIDE-VIEW" || type == "HATCH" || type == "DWG-PREVIEW" ||
           type == "BLOCK-VIEW";
}

void FormPane::makeCadView(Control& control) {
    Control* self = &control;
    if (control.spec.type == "HATCH") {
        control.widget = new HatchView(this);
        return;
    }
    if (control.spec.type == "BLOCK-VIEW") {
        control.widget = new BlockView(this);
        return;
    }
    CadView* view = control.spec.type == "DWG-PREVIEW"
        ? static_cast<CadView*>(new DwgPreviewView(this)) : new SlideView(this);
    view->painted = [this, self, view]() {
        userEvent(*self, "Paint", {Sexp::makeBool(view->hasFocus())});
    };
    control.widget = view;
}

void FormPane::applyCadView(Control& control, const QString& key) {
    if (control.spec.type == "BLOCK-VIEW") {
        applyBlockView(control, key);
        return;
    }
    if (auto* preview = dynamic_cast<DwgPreviewView*>(control.widget)) {
        if (key == "dwgname") preview->setFile(control.spec.text("DwgName"));
        return;
    }
    auto* view = dynamic_cast<HatchView*>(control.widget);
    if (!view || key != "hatchscale") return;
    auto it = control.spec.properties.find("hatchscale");
    view->scale = it == control.spec.properties.end()
        ? 5 : real({it.value().value}, 0);
    view->update();
}

bool FormPane::cadViewEvent(Control& control, QEvent* event) {
    auto* view = static_cast<CadView*>(control.widget);
    // the others are buttons of Windows
    auto* block = dynamic_cast<BlockView*>(view);
    const bool slide = !block && control.spec.type != "HATCH";
    switch (event->type()) {
        case QEvent::MouseButtonPress:
        case QEvent::MouseButtonDblClick:
        case QEvent::MouseButtonRelease: {
            auto* what = static_cast<QMouseEvent*>(event);
            const bool left = what->button() == Qt::LeftButton;
            const bool right = what->button() == Qt::RightButton;
            if (!left && !right && what->button() != Qt::MiddleButton) {
                return false;
            }
            SexpList arguments = mouseArguments(control, *what);
            if (block && event->type() == QEvent::MouseButtonRelease) {
                block->release(what->button());
            } else if (block) {
                block->press(what->position(), what->button());
            }
            if (event->type() == QEvent::MouseButtonPress) {
                view->clicks = 1;
                userEvent(control, "MouseDown", arguments);
                return true;
            }
            if (event->type() == QEvent::MouseButtonDblClick) {
                view->clicks = 2;
                userEvent(control, "MouseDblClick", arguments);
                // a slide view is a button of Windows, which says it at once
                if (slide && left) userEvent(control, "DblClicked");
                if (slide && right) userEvent(control, "RightDblClick");
                return true;
            }
            int clicks = std::exchange(view->clicks, 0);
            if (slide) {
                userEvent(control, "MouseUp", arguments);
                if (right) userEvent(control, "RightClick");
                if (left && clicks == 1 &&
                    view->rect().contains(what->position().toPoint())) {
                    userEvent(control, "Clicked");
                }
            } else {
                if (clicks) {
                    if (left) {
                        userEvent(control, clicks == 2 ? "DblClicked" : "Clicked");
                    } else if (right) {
                        userEvent(control, clicks == 2 ? "RightDblClick"
                                                       : "RightClick");
                    }
                }
                userEvent(control, "MouseUp", arguments);
            }
            return true;
        }
        case QEvent::Enter:
            if (slide) userEvent(control, "MouseEntered");
            return false;
        case QEvent::Leave:
            if (slide) userEvent(control, "MouseMovedOff");
            return false;
        case QEvent::Wheel:
            if (block) {
                return block->wheel(
                    static_cast<QWheelEvent*>(event)->angleDelta().y());
            }
            return slide && wheelHandled(control, *static_cast<QWheelEvent*>(event));
        case QEvent::KeyPress:
        case QEvent::KeyRelease: {
            if (!slide) return false;
            auto* what = static_cast<QKeyEvent*>(event);
            const bool down = event->type() == QEvent::KeyPress;
            keyHandled(control, *what);
            const bool enter = what->key() == Qt::Key_Return ||
                               what->key() == Qt::Key_Enter;
            if (what->isAutoRepeat()) return false;
            // with a handler, Enter is not for the form
            return ((down && enter) || (!down && what->key() == Qt::Key_Space)) &&
                   handled(control, "Clicked");
        }
        default: return false;
    }
}

Sexp FormPane::callCadView(Control& control, const QString& name,
                           const SexpList& arguments) {
    const Sexp yes = Sexp::makeBool(true);
    if (auto* view = dynamic_cast<SlideView*>(control.widget)) {
        if (name == "load" && arguments.size() == 2) {
            return view->load(decodeText(arguments[0]), decodeText(arguments[1]))
                ? yes : Sexp::makeNil();
        }
        if (name == "clear") {
            view->clear();
            return yes;
        }
    }
    if (auto* view = dynamic_cast<BlockView*>(control.widget)) {
        if (name == "zoom" && arguments.size() == 1) {
            view->zoom(real(arguments, 0));
            return yes;
        }
    }
    if (auto* view = dynamic_cast<HatchView*>(control.widget)) {
        if (name == "setpattern" && arguments.size() == 2) {
            std::vector<HatchView::Lines> lines;
            for (const Sexp& item : arguments[1].asList()) {
                const SexpList& numbers = item.asList();
                HatchView::Lines family{real(numbers, 0), real(numbers, 1),
                                        real(numbers, 2), real(numbers, 3),
                                        real(numbers, 4), {}};
                for (size_t i = 5; i < numbers.size(); ++i) {
                    family.dashes.push_back(real(numbers, i));
                }
                lines.push_back(std::move(family));
            }
            view->setPattern(isTrue(arguments[0]), std::move(lines));
            return yes;
        }
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
