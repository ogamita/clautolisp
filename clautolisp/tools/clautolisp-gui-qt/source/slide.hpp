#pragma once
//
// The slides of a CAD: the files .sld, and .slb which hold several.

#include <QByteArray>
#include <QColor>
#include <QRect>
#include <QString>

#include <functional>
#include <optional>

class QPainter;

namespace clautolisp {

class Slide {
public:
    // The slide in FILE, or that called NAME when it is a library; nothing when
    // there is none.
    static std::optional<Slide> read(const QString& file,
                                     const QString& name = QString());
    // The same for "file(name)", as DCL writes it.
    static std::optional<Slide> readNamed(const QString& text);
    // OCTETS are those of a file .sld.
    static std::optional<Slide> parse(const QByteArray& octets);

    QSize size() const { return size_; }
    // The largest place in RECT with the proportions of the slide, in its middle.
    QRect fit(const QRect& rect) const;
    // Draw it over the whole of PLACE. COLOR gives those of the CAD's numbers.
    void draw(QPainter& painter, const QRect& place,
              const std::function<QColor(int)>& color) const;

private:
    QByteArray records_;
    QSize size_;
    bool bigEndian_ = false;
};

// Colour 7 is white on a dark background and black on a light one.
bool isDark(const QColor& background);

} // namespace clautolisp
