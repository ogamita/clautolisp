// The small picture that a CAD saves in a .dwg file. Where it is comes from the
// specification of the format by the Open Design Alliance.

#include "dwg_preview.hpp"

#include <QFile>
#include <QPainter>
#include <QtEndian>

namespace clautolisp {

namespace {

const quint32 largestPreview = 64 << 20;

quint32 number(const QByteArray& octets, qsizetype at) {
    return at >= 0 && at + 4 <= octets.size()
        ? qFromLittleEndian<quint32>(octets.constData() + at) : 0;
}

// A bitmap as it is in a .bmp file, but without the header of the file.
QImage bitmap(const QByteArray& octets) {
    if (octets.size() < 40 || number(octets, 0) != 40) return QImage();
    const int depth = static_cast<uchar>(octets[14]);
    quint32 colors = number(octets, 32);
    if (colors == 0 && depth <= 8) colors = 1u << depth;
    if (colors > 256) return QImage();
    QByteArray header("BM");
    for (quint32 value : {quint32(octets.size() + 14), 0u, 14 + 40 + 4 * colors}) {
        value = qToLittleEndian(value);
        header.append(reinterpret_cast<const char*>(&value), 4);
    }
    return QImage::fromData(header + octets, "BMP");
}

} // namespace

QImage dwgPreview(const QString& path) {
    // where the previews are; there: 16 octets that mark them, their size, how
    // many they are, then for each what it is, where, and its size
    static const QByteArray mark = QByteArray::fromHex(
        "1f256d07d43628289d57ca3f9d44102b");
    enum { Bitmap = 2, Png = 6 };
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) return QImage();
    const QByteArray start = file.read(17);
    if (!start.startsWith("AC") || !file.seek(number(start, 13)) ||
        file.read(16) != mark) {
        return QImage();
    }
    const QByteArray count = file.read(5);
    if (count.size() < 5) return QImage();
    const QByteArray entries = file.read(9 * static_cast<uchar>(count[4]));
    for (qsizetype at = 0; at + 9 <= entries.size(); at += 9) {
        const int kind = static_cast<uchar>(entries[at]);
        const quint32 size = number(entries, at + 5);
        if ((kind != Bitmap && kind != Png) || size > largestPreview ||
            !file.seek(number(entries, at + 1))) {
            continue;
        }
        const QByteArray octets = file.read(size);
        QImage image = kind == Png ? QImage::fromData(octets, "PNG")
                                   : bitmap(octets);
        if (image.isNull()) continue;
        image = image.convertToFormat(QImage::Format_ARGB32);
        // the corner has the colour of the background
        const QRgb back = image.pixel(0, image.height() - 1) | 0xff000000;
        for (int y = 0; y < image.height(); ++y) {
            auto* line = reinterpret_cast<QRgb*>(image.scanLine(y));
            for (int x = 0; x < image.width(); ++x) {
                if (qAlpha(line[x]) != 255 || line[x] == back) line[x] = 0;
            }
        }
        return image;
    }
    return QImage();
}

void drawPreview(QPainter& painter, const QRect& place, const QImage& preview,
                 const QColor& background) {
    if (preview.isNull() || place.isEmpty()) return;
    QImage image = preview;
    const QRgb back = background.rgb() | 0xff000000;
    for (int y = 0; y < image.height(); ++y) {
        auto* line = reinterpret_cast<QRgb*>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            if (line[x] == back) line[x] = ~back | 0xff000000;
        }
    }
    QSize size = image.size();
    if (size.width() > place.width() || size.height() > place.height()) {
        size = size.scaled(place.size(), Qt::KeepAspectRatio)
                   .expandedTo(QSize(1, 1));
        image = image.scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    painter.drawImage(place.left() + (place.width() - size.width()) / 2,
                      place.top() + (place.height() - size.height()) / 2, image);
}

} // namespace clautolisp
