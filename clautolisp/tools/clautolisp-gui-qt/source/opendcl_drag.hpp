#pragma once
//
// Drag and drop between the controls of OpenDCL forms, and from other programs.
//
// A Dragging looks at the events of the controls of one FormPane before the pane
// does. clautolisp has the items of the lists and of the trees: what is dropped on
// them, or taken from them, is said to it with the events Dropped and Taken of
// autolisp-opendcl/documentation/wire-protocol.org.

#include "opendcl_form.hpp"

#include <QDrag>
#include <QHash>
#include <QPointer>

#include <functional>
#include <memory>
#include <optional>

class QDropEvent;
class QMimeData;
class QRubberBand;

namespace clautolisp {

class Dragging : public QObject {
public:
    explicit Dragging(FormPane* pane);

    // CONTROL has just got its widget.
    void watch(Control& control);
    // The properties DragnDropAllow... of CONTROL have changed.
    void apply(Control& control);

    bool eventFilter(QObject* object, QEvent* event) override;

    // What the user does with the next drag when it is played.
    static std::function<Qt::DropAction(QDrag&, Qt::DropActions)> perform;

private:
    // Where a drag comes from. Its items are rows, or the number of an item of a
    // tree, or where the text begins and ends.
    struct Origin {
        QPointer<Dragging> from;
        Control* control = nullptr;
        QList<long long> items;
        bool dropped = false;           // on a control: all is done there
    };
    // The place under the mouse: an item of a tree or none, or a point.
    struct Place {
        long long item = 0;
        QPoint point;
        bool operator==(const Place& other) const {
            return item == other.item && point == other.point;
        }
    };

    FormPane* const pane_;
    QHash<QObject*, Control*> watched_;

    // The left button is down on a control one can drag from.
    Control* armed_ = nullptr;
    QPointer<QWidget> armedWidget_;
    QPoint armedAt_;
    bool withheld_ = false;             // the control has not heard of it
    bool replaying_ = false;
    bool asking_ = false;               // the handler of DragnDropBegin

    // The control under the mouse, and what the program says of its place.
    Control* over_ = nullptr;
    std::optional<Place> asked_;
    int question_ = 0;                  // the number of the last one
    bool waiting_ = false;
    Qt::DropAction answer_ = Qt::IgnoreAction;
    Qt::DropAction effect_ = Qt::IgnoreAction;
    QPointer<QRubberBand> mark_;

    static std::shared_ptr<Origin> origin_; // of the drag under way

    bool press(Control& control, QWidget* widget, QEvent* event);
    bool move(QObject* object, QEvent* event);
    void begin();
    void start(const std::shared_ptr<Origin>& origin, const QString& text,
               Qt::DropActions actions);
    void forgetPress(Control& control);
    void takeAway(const Origin& origin);

    static std::shared_ptr<Origin> originOf(const QMimeData& data);
    bool isSame(const std::shared_ptr<Origin>& origin,
                const Control& control) const;
    Place placeAt(Control& control, QWidget* widget, QPoint at) const;
    // The item a new one goes before.
    int insertionAt(Control& control, QWidget* widget, QPoint at) const;
    Sexp toWire(const Control& control, const Place& place) const;
    void enter(Control& control, QWidget* widget, QDropEvent& event);
    void over(Control& control, QWidget* widget, QDropEvent& event);
    void leave();
    void showMark(Control& control, QWidget* widget, QPoint at);
    void drop(Control& control, QWidget* widget, QDropEvent& event);
    // What OpenDCL does without a handler; return whether it does something.
    bool put(Control& control, QWidget* widget, QPoint at, const QString& text,
             const std::shared_ptr<Origin>& origin, Qt::DropAction effect);
    bool putInText(Control& control, QPoint at, const QString& text, bool move);
};

} // namespace clautolisp
