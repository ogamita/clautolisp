#pragma once
//
// The OpenDCL controls that show what a CAD draws: slides, hatch patterns.

#include "opendcl_project.hpp"
#include "slide.hpp"

#include <QFrame>
#include <QPixmap>

#include <functional>
#include <optional>
#include <vector>

namespace clautolisp {

// What both have: the focus, a border that a program sets, the clicks.
class CadView : public QFrame {
public:
    explicit CadView(QWidget* parent);
    void setHighlight(const QColor& color);
    // The colour of a number of the CAD, on this background.
    QColor color(long long number) const;
    // The mouse is down, once or twice; which button.
    int clicks = 0;
protected:
    void paintEvent(QPaintEvent* event) override;
    virtual void paintContents(QPainter& painter) = 0;
private:
    QColor highlight_;                  // invalid: none
};

// What a program draws in it stays until the slide or the size changes.
class SlideView : public CadView {
public:
    using CadView::CadView;
    std::function<void()> painted;      // called after each painting
    bool load(const QString& file, const QString& name);
    void clear();
    void paintAgain();
    // One drawing of the message :draw.
    void draw(const Sexp& drawing);
protected:
    void paintContents(QPainter& painter) override;
    void showEvent(QShowEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void changeEvent(QEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;
private:
    std::optional<Slide> slide_;
    QPixmap canvas_;
    void ready();
};

class HatchView : public CadView {
public:
    using CadView::CadView;
    // Parallel lines: the direction of the first in degrees, a point of it, how
    // far the next is, along it and beside it, then its dashes: a length, a gap
    // when it is negative, a point when it is 0. All this for a scale of 1.
    struct Lines {
        double angle, x, y, along, beside;
        std::vector<double> dashes;
    };
    double scale = 1;
    void setPattern(bool solid, std::vector<Lines> lines);
protected:
    void paintContents(QPainter& painter) override;
private:
    bool solid_ = false;
    std::vector<Lines> lines_;
    void paintLines(QPainter& painter, const Lines& lines);
};

} // namespace clautolisp
