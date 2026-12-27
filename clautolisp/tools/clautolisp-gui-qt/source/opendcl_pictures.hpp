#pragma once
//
// The OpenDCL controls that draw: graphic buttons, picture boxes, splitters.

#include "opendcl_images.hpp"

#include <QFrame>
#include <QPixmap>
#include <QPushButton>

#include <functional>
#include <optional>

namespace clautolisp {

class GraphicButton : public QPushButton {
public:
    explicit GraphicButton(QWidget* parent);
    int style = 0;                      // the property GraphicButtonStyle
    OpenDclPicture picture;
    OpenDclPicture mouseOver;
protected:
    void paintEvent(QPaintEvent* event) override;
    void enterEvent(QEnterEvent* event) override;
    void leaveEvent(QEvent* event) override;
};

// What a program draws in a picture box is on top of its picture, and goes when
// OpenDCL paints the box again, which it says with the event Paint. That is when
// the box appears, or changes its size or picture, and not when Qt has to draw
// the window again: there is a copy for that.
class PictureBox : public QFrame {
public:
    explicit PictureBox(QWidget* parent);

    std::function<void()> painted;      // called after each painting
    bool paintsForFocus = false;        // paint when the focus comes or goes too

    void setPicture(const OpenDclPicture& picture);
    // False when there is no picture in FILE; STRETCH: as large as possible.
    bool load(const QString& file, bool stretch);
    void paintAgain();
    void store() { stored_ = canvas_; }
    // One drawing of the message :draw; throws std::runtime_error for one that
    // is not known.
    void draw(const Sexp& drawing, const OpenDclPictures& pictures);

protected:
    void paintEvent(QPaintEvent* event) override;
    void showEvent(QShowEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void changeEvent(QEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;

private:
    OpenDclPicture picture_;
    bool stretch_ = false;
    QPixmap canvas_;
    std::optional<QPixmap> stored_;     // shown instead of the picture
};

class Splitter : public QWidget {
public:
    explicit Splitter(QWidget* parent) : QWidget(parent) {}
    int style = 0;                      // the property EdgeStyle
    // It can go left and right, or else up and down.
    bool isVertical() const { return width() <= height(); }
    std::function<bool()> pressed;      // false: it is not to be dragged
    std::function<void(int)> dragged;   // where its left or top edge should be
protected:
    void paintEvent(QPaintEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
private:
    bool dragging_ = false;
    QPoint start_;
};

} // namespace clautolisp
