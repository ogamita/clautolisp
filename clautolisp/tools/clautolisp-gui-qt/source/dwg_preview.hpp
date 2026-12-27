#pragma once
//
// The small picture that a CAD saves in a .dwg file.

#include <QImage>
#include <QString>

class QPainter;

namespace clautolisp {

// Its background is transparent. Null when FILE has none.
QImage dwgPreview(const QString& file);

// Draw PREVIEW in the middle of PLACE, smaller if it must be, never larger, on
// BACKGROUND: what has the same colour is inverted, to be seen.
void drawPreview(QPainter& painter, const QRect& place, const QImage& preview,
                 const QColor& background);

} // namespace clautolisp
