#include "opendcl_blocks.hpp"
#include "opendcl_form.hpp"
#include "opendcl_table.hpp"

#include <QFontMetricsF>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>
#include <cmath>
#include <stdexcept>

namespace clautolisp {

// ---- Points -----------------------------------------------------------------

double Point3::length() const { return std::sqrt(dot(*this)); }

Point3 Point3::unit() const {
    const double l = length();
    return l > 0 ? *this * (1 / l) : Point3{0, 0, 1};
}

// ---- Reading a scene --------------------------------------------------------

namespace {

double number(const Sexp& item) {
    const double value = item.type() == Sexp::Type::Integer
        ? static_cast<double>(item.asInt())
        : item.type() == Sexp::Type::Double ? item.asDouble() : 0;
    return std::isfinite(value) ? value : 0;
}

Point3 pointOf(const SexpList& numbers) {
    return {number(numbers.at(0)), number(numbers.at(1)), number(numbers.at(2))};
}

// The numbers from START on, three for a point.
std::vector<Point3> pointsOf(const SexpList& numbers, size_t start, double step) {
    std::vector<Point3> points;
    for (size_t i = start; i + 2 < numbers.size(); i += 3) {
        points.push_back(Point3{number(numbers[i]), number(numbers[i + 1]),
                                number(numbers[i + 2])} * step);
    }
    return points;
}

} // namespace

BlockScene BlockScene::read(const Sexp& form) {
    BlockScene scene;
    if (form.type() != Sexp::Type::List || form.asList().empty()) return scene;
    const SexpList& parts = form.asList();
    scene.center = pointOf(parts.at(0).asList());
    scene.size = pointOf(parts.at(1).asList());
    const double step = number(parts.at(2));
    if (parts.at(3).type() != Sexp::Type::List) return scene;
    for (const Sexp& one : parts[3].asList()) {
        const SexpList& data = one.asList();
        const std::string kind = data.at(0).asKeyword();
        Item item;
        item.color = data.at(1);
        if (kind == "LINE") {
            item.loops.push_back(pointsOf(data, 2, step));
        } else if (kind == "FILL") {
            item.kind = Item::Fill;
            for (size_t i = 2; i < data.size(); ++i) {
                item.loops.push_back(pointsOf(data[i].asList(), 0, step));
            }
        } else if (kind == "FACE") {
            item.kind = Item::Face;
            item.hidden = static_cast<int>(data.at(2).asInt());
            item.loops.push_back(pointsOf(data, 3, step));
        } else if (kind == "TEXT") {
            item.kind = Item::Text;
            item.text = decodeText(data.at(2));
            item.loops.push_back(pointsOf(data, 3, step));
            if (item.loops[0].size() != 3) continue;
        } else {
            throw std::runtime_error("There is no item " + kind + " in a scene.");
        }
        if (!item.loops.empty() && !item.loops[0].empty()) {
            scene.items.push_back(std::move(item));
        }
    }
    return scene;
}

// ---- Camera -----------------------------------------------------------------

void Camera::lookAt(const BlockScene& scene, const Point3& direction) {
    target = scene.center;
    z = direction.unit();
    // the arbitrary axis of the CADs
    const bool up = std::abs(z.x) < 1 / 64.0 && std::abs(z.y) < 1 / 64.0;
    x = (up ? Point3{0, 1, 0} : Point3{0, 0, 1}).cross(z).unit();
    y = z.cross(x);
    auto extent = [&scene](const Point3& axis) {
        const Point3& size = scene.size;
        return qMax(std::abs(axis.x) * size.x + std::abs(axis.y) * size.y +
                        std::abs(axis.z) * size.z, 2e-11);
    };
    width = extent(x);
    height = extent(y);
}

double Camera::scale(QSizeF room) const {
    return qMin(qMax(room.width(), 1.0) / width, qMax(room.height(), 1.0) / height);
}

void Camera::zoom(double factor) {
    if (!(factor > 0) || !std::isfinite(factor)) return;
    // so far away or so near that nothing more is to be seen
    if (!(width / factor < 1e30 && width / factor > 1e-30)) return;
    width /= factor;
    height /= factor;
}

void Camera::turn(QPointF from, QPointF to) {
    auto onBall = [](QPointF at) {
        const double far = at.x() * at.x() + at.y() * at.y();
        const Point3 point{at.x(), at.y(), far < 1 ? std::sqrt(1 - far) : 0};
        return point.unit();
    };
    const Point3 cross = onBall(from).cross(onBall(to));
    const double sine = qMin(cross.length(), 1.0);
    if (!(sine > 1e-12)) return;
    const Point3 local = cross.unit();
    const Point3 axis = x * local.x + y * local.y + z * local.z;
    // the user turns the scene: the camera goes the other way
    const double c = std::sqrt(1 - sine * sine), s = -sine;
    auto turned = [&axis, c, s](const Point3& v) {
        return v * c + axis.cross(v) * s + axis * (axis.dot(v) * (1 - c));
    };
    z = turned(z).unit();
    x = turned(x);
    x = (x - z * z.dot(x)).unit();
    y = z.cross(x);
}

// ---- Drawing ----------------------------------------------------------------

void drawScene(QPainter& painter, QRectF room, const BlockScene& scene,
               const Camera& camera, Faces faces, const QColor& background,
               const std::function<QColor(const Sexp&)>& color) {
    const double scale = camera.scale(room.size());
    const Point3 offset = scene.center - camera.target;
    const QPointF middle = room.center();
    auto place = [&](const Point3& point) {
        const Point3 from = point + offset;
        // what is too far for a painter is not seen
        return QPointF(
            qBound(-1e7, middle.x() + scale * from.dot(camera.x), 1e7),
            qBound(-1e7, middle.y() - scale * from.dot(camera.y), 1e7));
    };
    auto places = [&place](const std::vector<Point3>& points) {
        QPolygonF polygon;
        polygon.reserve(static_cast<qsizetype>(points.size()));
        for (const Point3& point : points) polygon.append(place(point));
        return polygon;
    };
    auto edges = [&](const BlockScene::Item& item) {
        const QPolygonF corners = places(item.loops[0]);
        for (qsizetype i = 0; i < corners.size(); ++i) {
            if (item.hidden >> qMin<qsizetype>(i, 30) & 1) continue;
            painter.drawLine(corners[i], corners[(i + 1) % corners.size()]);
        }
    };

    if (faces != Faces::Edges) {        // the nearest last
        std::vector<std::pair<double, const BlockScene::Item*>> order;
        for (const auto& item : scene.items) {
            if (item.kind != BlockScene::Item::Face) continue;
            double depth = 0;
            for (const Point3& point : item.loops[0]) depth += point.dot(camera.z);
            order.emplace_back(depth / static_cast<double>(item.loops[0].size()),
                               &item);
        }
        std::stable_sort(order.begin(), order.end(),
                         [](const auto& a, const auto& b) {
                             return a.first < b.first;
                         });
        for (const auto& [depth, item] : order) {
            const auto& points = item->loops[0];
            const QColor ink = color(item->color);
            if (points.size() > 2) {
                Point3 normal = (points[1] - points[0]).cross(points[2] - points[0]);
                if (points.size() > 3 && !(normal.length() > 0)) {
                    normal = (points[2] - points[0]).cross(points[3] - points[0]);
                }
                const double light = 0.3 + 0.7 * std::abs(normal.unit().dot(camera.z));
                const QColor fill = faces == Faces::Hiding ? background
                    : QColor::fromRgbF(static_cast<float>(ink.redF() * light),
                                       static_cast<float>(ink.greenF() * light),
                                       static_cast<float>(ink.blueF() * light));
                painter.setPen(fill);           // no gap between two faces
                painter.setBrush(fill);
                painter.drawPolygon(places(points));
            }
            if (faces != Faces::Shaded || points.size() < 3) {
                painter.setPen(faces == Faces::ShadedWithEdges ? ink.darker(300)
                                                               : ink);
                edges(*item);
            }
        }
    }

    QFont font;
    font.setPixelSize(100);
    const QFontMetricsF metrics(font);
    for (const auto& item : scene.items) {
        const QColor ink = color(item.color);
        painter.setPen(ink);
        switch (item.kind) {
            case BlockScene::Item::Line: {
                const QPolygonF chain = places(item.loops[0]);
                if (chain.size() == 1) painter.drawPoint(chain[0]);
                else painter.drawPolyline(chain);
                break;
            }
            case BlockScene::Item::Fill: {
                QPainterPath path;
                for (const auto& loop : item.loops) {
                    path.addPolygon(places(loop));
                    path.closeSubpath();
                }
                painter.fillPath(path, ink);
                break;
            }
            case BlockScene::Item::Face:
                if (faces == Faces::Edges) edges(item);
                break;
            case BlockScene::Item::Text: {
                const auto& points = item.loops[0];
                const QPointF origin = place(points[0]);
                const QPointF along = place(points[0] + points[1]) - origin;
                const QPointF up = place(points[0] + points[2]) - origin;
                if (std::hypot(up.x(), up.y()) < 2) {   // too small to be read
                    painter.drawLine(origin, origin + along);
                    break;
                }
                const double advance =
                    qMax(metrics.horizontalAdvance(item.text), 1.0);
                const double capital = qMax(metrics.capHeight(), 1.0);
                QPainterPath path;
                path.addText(0, 0, font, item.text);
                const QTransform turn(along.x() / advance, along.y() / advance,
                                      -up.x() / capital, -up.y() / capital,
                                      origin.x(), origin.y());
                painter.save();
                painter.setRenderHint(QPainter::Antialiasing);
                painter.fillPath(turn.map(path), ink);
                painter.restore();
                break;
            }
        }
    }
}

// ---- BlockView --------------------------------------------------------------

void BlockView::setScene(const Sexp& scene) {
    scene_ = BlockScene::read(scene);
    if (scene.type() == Sexp::Type::Nil) {      // it is cleared
        seen_ = false;
        setHighlight(QColor());
    }
    update();
}

void BlockView::setView(const Sexp& view) {
    const SexpList& parts = view.asList();
    camera_.lookAt(scene_, pointOf(parts));
    const double zoom = number(parts.at(3));
    if (isTrue(parts.at(4)) && zoom > 0) {
        camera_.zoom(1 / (camera_.scale(contentsRect().size()) * zoom));
    } else if (zoom > 0) {
        camera_.zoom(zoom);
    }
    if (isTrue(parts.at(5))) setHighlight(QColor());
    seen_ = true;
    update();
}

void BlockView::zoom(double factor) {
    camera_.zoom(factor);
    update();
}

void BlockView::paintContents(QPainter& painter) {
    if (seen_) {
        const Faces faces = renderMode == 2 ? Faces::Edges
            : renderMode == 3 ? Faces::Hiding
            : renderMode >= 6 ? Faces::ShadedWithEdges : Faces::Shaded;
        drawScene(painter, contentsRect(), scene_, camera_, faces,
                  palette().color(QPalette::Window), [this](const Sexp& color) {
                      return colorAt({color}, 0);
                  });
    }
    if (mode == 1 && (orbitCircles || drag_ == Drag::Orbit) &&
        drag_ != Drag::Pan) {
        paintOrbitCircles(painter);
    }
}

void BlockView::paintOrbitCircles(QPainter& painter) const {
    const QRect room = contentsRect();
    const int radius = qMin(room.width(), room.height()) / 2 - 20;
    if (radius <= 0) return;
    const QPoint middle = room.center();
    painter.setPen(QColor(0, 255, 0));
    painter.setBrush(Qt::NoBrush);
    painter.drawEllipse(middle, radius, radius);
    for (const QPoint& side : {QPoint(radius, 0), QPoint(-radius, 0),
                               QPoint(0, radius), QPoint(0, -radius)}) {
        painter.drawEllipse(middle + side, 9, 9);
    }
}

bool BlockView::wheel(int delta) {
    if (!seen_ || mode == 0 || delta == 0) return false;
    zoom(delta < 0 ? 0.9 : 1.1);
    return true;
}

void BlockView::press(QPointF at, Qt::MouseButton button) {
    if (!seen_ || mode == 0) return;
    if (button == Qt::MiddleButton) {
        drag_ = Drag::Pan;
    } else if (button == Qt::LeftButton) {
        drag_ = mode == 1 ? Drag::Orbit : mode == 2 ? Drag::Pan : Drag::Zoom;
    } else {
        return;
    }
    last_ = at;
    setCursor(drag_ == Drag::Pan ? Qt::ClosedHandCursor
              : drag_ == Drag::Zoom ? Qt::SizeVerCursor : Qt::SizeAllCursor);
    update();
}

void BlockView::move(QPointF at) {
    if (drag_ == Drag::None) return;
    const QRectF room = contentsRect();
    const QPointF by = at - last_;
    if (drag_ == Drag::Zoom) {          // upwards is nearer
        zoom(qBound(0.1, 1 - by.y() / qMax(room.height(), 1.0), 10.0));
    } else if (drag_ == Drag::Pan) {
        const double unit = 1 / camera_.scale(room.size());
        camera_.target = camera_.target + camera_.x * (-by.x() * unit) +
                         camera_.y * (by.y() * unit);
    } else {
        const double radius = qMax(qMin(room.width(), room.height()) * 0.4, 1.0);
        auto onBall = [&room, radius](QPointF point) {
            const QPointF from = point - room.center();
            return QPointF(from.x() / radius, -from.y() / radius);
        };
        camera_.turn(onBall(last_), onBall(at));
    }
    last_ = at;
    update();
}

void BlockView::release(Qt::MouseButton button) {
    if (button != Qt::LeftButton && button != Qt::MiddleButton) return;
    if (drag_ == Drag::None) return;
    drag_ = Drag::None;
    unsetCursor();
    update();
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::applyBlockView(Control& control, const QString& key) {
    auto* view = static_cast<BlockView*>(control.widget);
    const OpenDclObject& spec = control.spec;
    const Sexp value = spec.properties.value(key).value;
    if (key == "scene") {
        view->setScene(value);
    } else if (key == "view") {
        if (value.type() == Sexp::Type::List) view->setView(value);
    } else {
        view->mode = static_cast<int>(spec.integer("InterfaceMode", 1));
        view->renderMode = static_cast<int>(spec.integer("RenderMode", 5));
        view->orbitCircles = spec.flag("ShowOrbitCircles");
        view->update();
    }
}

void FormPane::applyBlockScenes(Control& control) {
    auto* list = static_cast<ListView*>(control.widget);
    const Sexp value = control.spec.properties.value("blockscenes").value;
    QVector<QImage> images;
    if (value.type() == Sexp::Type::List) {
        const QPalette& palette = list->palette();
        const QColor background = palette.color(QPalette::Base);
        const long long ink = isDark(background) ? 0xFFFFFF : 0;
        for (const Sexp& form : value.asList()) {
            const BlockScene scene = BlockScene::read(form);
            QImage image(32, 32, QImage::Format_ARGB32_Premultiplied);
            image.fill(Qt::transparent);
            if (!scene.isEmpty()) {
                Camera camera;
                camera.lookAt(scene, {0, 0, 1});
                QPainter painter(&image);
                drawScene(painter, QRectF(1, 1, 30, 30), scene, camera,
                          Faces::Edges, background, [&](const Sexp& color) {
                    if (color.type() == Sexp::Type::List &&
                        color.asList().size() == 3) {
                        const SexpList& parts = color.asList();
                        return QColor(static_cast<int>(parts[0].asInt()) & 255,
                                      static_cast<int>(parts[1].asInt()) & 255,
                                      static_cast<int>(parts[2].asInt()) & 255);
                    }
                    const long long number = color.asInt();
                    return number == 7 ? QColor(QRgb(ink))
                                       : openDclColor(number, palette);
                });
            }
            images.append(image);
        }
    }
    list->setImages(images);
}

} // namespace clautolisp
