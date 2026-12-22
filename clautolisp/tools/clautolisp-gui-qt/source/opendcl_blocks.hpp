#pragma once
//
// What is in a block of a CAD, seen from any side: the OpenDCL block view, and
// the images of a block list. autolisp-opendcl/source/block-lines.lisp makes the
// scenes.

#include "opendcl_views.hpp"

#include <QString>

#include <functional>
#include <vector>

namespace clautolisp {

struct Point3 {
    double x = 0, y = 0, z = 0;
    double dot(const Point3& o) const { return x * o.x + y * o.y + z * o.z; }
    Point3 cross(const Point3& o) const {
        return {y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x};
    }
    Point3 operator+(const Point3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Point3 operator-(const Point3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Point3 operator*(double k) const { return {x * k, y * k, z * k}; }
    double length() const;
    // One unit long, or the Z axis when it has no length.
    Point3 unit() const;
};

struct BlockScene {
    struct Item {
        enum Kind { Line, Fill, Face, Text } kind = Line;
        Sexp color;
        std::vector<std::vector<Point3>> loops;     // one, but for a Fill
        int hidden = 0;                 // the edges of a Face not to be drawn
        QString text;                   // its loop is: origin, along, up
    };
    Point3 center, size;
    std::vector<Item> items;
    // Throws std::runtime_error, or std::out_of_range.
    static BlockScene read(const Sexp& scene);
    bool isEmpty() const { return items.empty(); }
};

// From where a scene is seen: the point in the middle, the axes of the screen,
// Z towards the user, and the size of what there must be room for.
struct Camera {
    Point3 target, x{1, 0, 0}, y{0, 1, 0}, z{0, 0, 1};
    double width = 1, height = 1;
    void lookAt(const BlockScene& scene, const Point3& direction);
    // In pixels for a unit.
    double scale(QSizeF room) const;
    void zoom(double factor);
    // Turn the scene as a ball that the user turns from FROM to TO, which are on
    // it when they are less than 1 from its middle.
    void turn(QPointF from, QPointF to);
};

enum class Faces { Edges, Hiding, Shaded, ShadedWithEdges };

void drawScene(QPainter& painter, QRectF room, const BlockScene& scene,
               const Camera& camera, Faces faces, const QColor& background,
               const std::function<QColor(const Sexp&)>& color);

class BlockView : public CadView {
public:
    using CadView::CadView;
    void setScene(const Sexp& scene);
    // (X Y Z ZOOM TO-SCALE NEW): the direction, 0 for all of the scene or what
    // enlarges it, or the units in a pixel; NEW removes the highlight.
    void setView(const Sexp& view);
    void zoom(double factor);
    int mode = 1;                       // of the mouse: none, orbit, pan, zoom
    int renderMode = 5;
    bool orbitCircles = false;
    // Return whether the wheel does something.
    bool wheel(int delta);
    void press(QPointF at, Qt::MouseButton button);
    void move(QPointF at);
    void release(Qt::MouseButton button);
protected:
    void paintContents(QPainter& painter) override;
private:
    enum class Drag { None, Orbit, Pan, Zoom };
    BlockScene scene_;
    Camera camera_;
    bool seen_ = false;                 // there is something, and a view of it
    Drag drag_ = Drag::None;
    QPointF last_;
    void paintOrbitCircles(QPainter& painter) const;
};

} // namespace clautolisp
