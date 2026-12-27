#pragma once
//
// The widgets of the OpenDCL controls that show a number: sliders, scroll bars,
// spin buttons, angle sliders and progress bars; and hyperlinks.

#include <QElapsedTimer>
#include <QProgressBar>
#include <QScrollBar>
#include <QSlider>
#include <QStringList>
#include <QTimer>
#include <QWidget>

#include <functional>

namespace clautolisp {

class Slider : public QSlider {
public:
    explicit Slider(QWidget* parent);
    void setVertical(bool vertical);
    std::function<void(int)> moved_;    // the user has moved it there
    std::function<void(int)> released_; // the mouse

protected:
    void keyPressEvent(QKeyEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
};

class ScrollBar : public QScrollBar {
public:
    explicit ScrollBar(QWidget* parent);
    std::function<void(int)> moved_;    // the user acts on it, and it is there
    std::function<void()> ended_;       // as often as Windows says so

protected:
    void mousePressEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void wheelEvent(QWheelEvent* event) override;

private:
    bool pressed_ = false;
};

// Two arrows, one above the other or side by side.
class SpinButton : public QWidget {
public:
    explicit SpinButton(QWidget* parent);
    void setVertical(bool vertical);
    std::function<void(int)> step_;     // the user wants it to change by this much
    // Where one presses to change it by a positive number, or a negative one.
    QRect arrowRect(bool up) const;

protected:
    void paintEvent(QPaintEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void changeEvent(QEvent* event) override;

private:
    bool vertical_ = true;
    int pressed_ = 0;                   // 1 or -1, the arrow that is pressed
    QTimer repeat_;
    QElapsedTimer since_;
    void step();
};

// A dial with a knob on it, from 0 to 359 degrees: 0 on the right, then
// anticlockwise.
class AngleSlider : public QWidget {
public:
    explicit AngleSlider(QWidget* parent);
    int value() const { return value_; }
    void setValue(int value);
    std::function<void(int)> moved_;    // the user has moved it there
    QPoint knob(int value) const;       // where its middle is

protected:
    void paintEvent(QPaintEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;

private:
    int value_ = 0;
    bool dragging_ = false;
    int side() const { return qMin(width(), height()); }
    void moveTo(int value);
    void dragTo(QPointF at);
};

class ProgressBar : public QProgressBar {
public:
    // Nothing, the time that is left, or the part that is done.
    enum Legend { None, Time, Percentage };
    explicit ProgressBar(QWidget* parent);
    void setPlain(bool plain);          // drawn here, not by the style
    void setSmooth(bool smooth);
    // CAPTIONS is second, seconds, minute, minutes, remaining.
    void setLegend(Legend legend, const QStringList& captions);
    void restart();                     // the time begins now
    QString legend(double seconds) const;   // SECONDS since then

protected:
    void paintEvent(QPaintEvent* event) override;

private:
    bool plain_ = false, smooth_ = false;
    Legend legend_ = None;
    QStringList captions_;
    QElapsedTimer started_;
    double done() const;                // from 0 to 1
};

class Hyperlink : public QWidget {
public:
    explicit Hyperlink(QWidget* parent);
    void setText(const QString& text);
    void setLink(const QString& link) { link_ = link; }

protected:
    void paintEvent(QPaintEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;

private:
    QString text_, link_;
    bool visited_ = false;
};

} // namespace clautolisp
