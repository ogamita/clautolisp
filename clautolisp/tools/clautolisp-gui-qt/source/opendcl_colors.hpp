#pragma once
//
// The dialog where the user chooses a colour of AutoCAD, by its number or, when the
// caller wants them too, a true colour.

#include <QColor>
#include <QString>
#include <QWidget>

#include <functional>
#include <optional>

namespace clautolisp {

// A colour of AutoCAD: 0 ByBlock, 1 to 255, 256 ByLayer; -1 for the true colour TRUE.
struct CadColor {
    int index = 7;
    QColor trueColor;
};

// As a CAD writes it: "ByLayer", "Red", "Color 30", "12,34,56".
QString nameOf(const CadColor& color);
// What the user means by TEXT, such a name or a number; true colours only when
// TRUECOLORS.
std::optional<CadColor> colorNamed(const QString& text, bool trueColors);

// All the colours that have a number, each in its square.
class ColorTable : public QWidget {
public:
    explicit ColorTable(QWidget* parent = nullptr);
    std::function<void(int index)> chosen;      // the user has clicked on it
    std::function<void()> taken;                // or has clicked twice
    void show(int index);                       // mark it; -1 for none
    QRect placeOf(int index) const;
    int at(QPoint place) const;                 // -1 for none
    QSize sizeHint() const override;

protected:
    void paintEvent(QPaintEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseDoubleClickEvent(QMouseEvent* event) override;
    bool event(QEvent* event) override;         // the names, as tool tips

private:
    int marked_ = -1;
};

// Open the dialog over PARENT, on NOW, and call THEN once it is closed, with nothing
// when the user has cancelled. THEN is not called when PARENT goes away before.
void chooseColor(QWidget* parent, const CadColor& now, bool trueColors,
                 std::function<void(std::optional<CadColor>)> then);

} // namespace clautolisp
