// The slides of a CAD. The format is that of the customization guide of AutoCAD.

#include "slide.hpp"

#include <QFile>
#include <QPainter>
#include <QPolygon>

namespace clautolisp {

namespace {

const qint64 largestFile = 64 << 20;

// The numbers in some octets, one after the other. After the end they are 0.
class Reader {
public:
    Reader(const QByteArray& octets, qsizetype at, bool bigEndian)
        : octets_(octets), at_(at), bigEndian_(bigEndian) {}
    bool has(int count) const { return octets_.size() - at_ >= count; }
    int octet() {
        return at_ < octets_.size() ? static_cast<uchar>(octets_[at_++]) : 0;
    }
    int signedOctet() { return static_cast<signed char>(octet()); }
    int word() {                        // of 16 bits
        int first = octet(), second = octet();
        return bigEndian_ ? first << 8 | second : second << 8 | first;
    }
    int signedWord() { return static_cast<qint16>(word()); }
private:
    const QByteArray& octets_;
    qsizetype at_;
    bool bigEndian_;
};

} // namespace

bool isDark(const QColor& background) {
    return background.isValid() && qGray(background.rgb()) < 128;
}

std::optional<Slide> Slide::parse(const QByteArray& octets) {
    // the name of the format, 86, its level, the width, the height, the
    // proportions, a filler, then 1234 in hexadecimal, that tells the order of
    // the octets
    static const QByteArray magic("AutoCAD Slide\r\n\x1a\0", 17);
    const int header = 31;
    if (!octets.startsWith(magic) || octets.size() < header) return {};
    if (octets[17] != 86 || octets[18] != 2) return {};
    Slide slide;
    if (octets.mid(29, 2) == "\x12\x34") slide.bigEndian_ = true;
    else if (octets.mid(29, 2) != "\x34\x12") return {};
    Reader reader(octets, 19, slide.bigEndian_);
    int width = reader.word(), height = reader.word();
    if (width == 0 || height == 0) return {};
    slide.size_ = QSize(width, height);
    slide.records_ = octets.mid(header);
    return slide;
}

std::optional<Slide> Slide::read(const QString& path, const QString& name) {
    QFile file(path);
    if (path.isEmpty() || !file.open(QIODevice::ReadOnly) ||
        file.size() > largestFile) {
        return {};
    }
    QByteArray octets = file.readAll();
    if (name.isEmpty()) return parse(octets);
    // A library: its name in 32 octets, then for each slide a name in 32 octets
    // and where it begins, up to an empty name.
    static const QByteArray magic("AutoCAD Slide Library 1.0\r\n\x1a", 28);
    if (!octets.startsWith(magic)) return {};
    for (qsizetype at = 32; at + 36 <= octets.size(); at += 36) {
        QByteArray entry = octets.mid(at, 32);
        if (entry[0] == 0) break;
        qsizetype end = entry.indexOf('\0');
        if (end >= 0) entry.truncate(end);
        if (name.compare(QString::fromLatin1(entry), Qt::CaseInsensitive) == 0) {
            quint32 start = 0;
            for (int i = 3; i >= 0; --i) {
                start = start << 8 | static_cast<uchar>(octets[at + 32 + i]);
            }
            // each slide says where it ends
            if (start >= quint64(octets.size())) return {};
            return parse(octets.mid(start));
        }
    }
    return {};
}

std::optional<Slide> Slide::readNamed(const QString& text) {
    qsizetype open = text.lastIndexOf('(');
    if (open <= 0 || !text.endsWith(')') || QFile::exists(text)) {
        return read(text);
    }
    return read(text.left(open), text.mid(open + 1, text.size() - open - 2));
}

QRect Slide::fit(const QRect& rect) const {
    QSize size = size_.scaled(rect.size(), Qt::KeepAspectRatio)
                     .expandedTo(QSize(1, 1));
    return QRect(rect.left() + (rect.width() - size.width()) / 2,
                 rect.top() + (rect.height() - size.height()) / 2,
                 size.width(), size.height());
}

void Slide::draw(QPainter& painter, const QRect& place,
                 const std::function<QColor(int)>& color) const {
    if (place.isEmpty()) return;
    auto point = [&](int x, int y) {
        // the origin is below on the left
        return QPoint(place.left() + int(qint64(x) * place.width() / size_.width()),
                      place.bottom() - int(qint64(y) * place.height() / size_.height()));
    };
    painter.save();
    painter.setClipRect(place, Qt::IntersectClip);
    painter.setPen(color(7));
    painter.setBrush(color(7));
    QPolygon polygon;
    bool filling = false;
    int x = 0, y = 0;                   // the last point
    Reader reader(records_, 0, bigEndian_);
    while (reader.has(2)) {
        int record = reader.word();
        int kind = record >> 8, low = record & 255;
        int near = static_cast<signed char>(low);
        if (kind < 0x80) {              // a line, of which this is the first x
            if (!reader.has(6)) break;
            int fromY = reader.signedWord();
            int toX = reader.signedWord(), toY = reader.signedWord();
            x = record;
            y = fromY;
            painter.drawLine(point(x, y), point(toX, toY));
        } else if (kind == 0xFB) {      // a line near the last point
            if (!reader.has(3)) break;
            int fromY = y + reader.signedOctet();
            int toX = x + reader.signedOctet(), toY = y + reader.signedOctet();
            x += near;
            y = fromY;
            painter.drawLine(point(x, y), point(toX, toY));
        } else if (kind == 0xFE) {      // a line from the last point
            if (!reader.has(1)) break;
            int toX = x + near, toY = y + reader.signedOctet();
            painter.drawLine(point(x, y), point(toX, toY));
            x = toX;
            y = toY;
        } else if (kind == 0xFD) {
            // a polygon: a record with their number, the points, another; the y
            // of the first and of the last is negative
            if (!reader.has(4)) break;
            int cornerX = reader.signedWord(), cornerY = reader.signedWord();
            if (cornerY >= 0) {
                if (filling) polygon << point(cornerX, cornerY);
            } else if (filling && !polygon.isEmpty()) {
                painter.drawPolygon(polygon);
                polygon.clear();
                filling = false;
            } else {
                filling = true;
            }
        } else if (kind == 0xFF) {      // another colour
            painter.setPen(color(low));
            painter.setBrush(color(low));
        } else if (kind != 0xF7) {      // FC, the end, or something unknown
            break;
        }
    }
    painter.restore();
}

} // namespace clautolisp
