#include "opendcl_images.hpp"

#include <QByteArray>
#include <QPainter>
#include <QtEndian>

namespace clautolisp {

namespace {

const Sexp* field(const Sexp& node, const char* keyword) {
    if (node.type() != Sexp::Type::List) return nullptr;
    const SexpList& items = node.asList();
    for (size_t i = 1; i + 1 < items.size(); i += 2) {
        if (items[i].type() == Sexp::Type::Keyword &&
            items[i].asKeyword() == keyword) {
            return &items[i + 1];
        }
    }
    return nullptr;
}

int integerField(const Sexp& node, const char* keyword) {
    const Sexp* value = field(node, keyword);
    return value && value->type() == Sexp::Type::Integer
        ? static_cast<int>(value->asInt()) : 0;
}

QByteArray octetsField(const Sexp& node, const char* keyword) {
    const Sexp* value = field(node, keyword);
    if (!value || value->type() != Sexp::Type::List ||
        value->asList().size() != 2 ||
        value->asList()[1].type() != Sexp::Type::String) {
        return QByteArray();
    }
    return QByteArray::fromBase64(
        QByteArray::fromStdString(value->asList()[1].asString()));
}

// The alpha of a bitmap of 32 bits a pixel, which Qt ignores when its header
// does not announce it: a grey image, or null when there is none.
QImage alphaOf(const QByteArray& file, const QSize& size) {
    if (file.size() < 34 || !file.startsWith("BM")) return QImage();
    const auto* data = reinterpret_cast<const uchar*>(file.constData());
    qint64 start = qFromLittleEndian<quint32>(data + 10);
    if (qFromLittleEndian<quint16>(data + 28) != 32 ||
        qFromLittleEndian<quint32>(data + 30) != 0) {
        return QImage();
    }
    qint64 row = 4LL * size.width();
    if (start + row * size.height() > file.size()) return QImage();
    bool fromBottom = qFromLittleEndian<qint32>(data + 22) > 0;
    QImage alpha(size, QImage::Format_Alpha8);
    if (alpha.isNull()) return alpha;
    for (int y = 0; y < size.height(); ++y) {
        int from = fromBottom ? size.height() - 1 - y : y;
        const uchar* source = data + start + row * from;
        uchar* target = alpha.scanLine(y);
        for (int x = 0; x < size.width(); ++x) target[x] = source[4 * x + 3];
    }
    return alpha;
}

bool isBlank(const QImage& alpha) {
    for (int y = 0; y < alpha.height(); ++y) {
        const uchar* line = alpha.constScanLine(y);
        for (int x = 0; x < alpha.width(); ++x) {
            if (line[x]) return false;
        }
    }
    return true;
}

// OpenDCL shows nothing where a bitmap has this grey.
QImage withoutLightGrey(const QImage& image) {
    QImage result = image.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < result.height(); ++y) {
        auto* line = reinterpret_cast<QRgb*>(result.scanLine(y));
        for (int x = 0; x < result.width(); ++x) {
            if ((line[x] & 0xffffff) == 0xc0c0c0) line[x] = 0;
        }
    }
    return result;
}

OpenDclPicture bitmap(const QImage& image) {
    OpenDclPicture picture;
    if (image.isNull()) return picture;
    picture.plain = image;
    picture.seeThrough = withoutLightGrey(image);
    return picture;
}

} // namespace

QVector<QImage> decodeImageList(const Sexp& node) {
    QVector<QImage> images;
    int width = integerField(node, "WIDTH");
    int height = integerField(node, "HEIGHT");
    int count = integerField(node, "COUNT");
    if (width <= 0 || height <= 0) return images;
    QByteArray file = octetsField(node, "IMAGE");
    QImage sheet = QImage::fromData(file);
    QImage mask = QImage::fromData(octetsField(node, "MASK"));
    QImage alpha = alphaOf(file, sheet.size());
    // The images are in rows; the sheet has room for more than there are.
    int columns = qMax(1, sheet.width() / width);
    int room = sheet.isNull() ? 0 : columns * (sheet.height() / height);
    for (int i = 0; i < qMin(count, 65536); ++i) {
        if (i >= room) {
            images.append(QImage());
            continue;
        }
        QRect place(i % columns * width, i / columns * height, width, height);
        QImage image = sheet.copy(place).convertToFormat(QImage::Format_ARGB32);
        QImage opacity = alpha.isNull() ? QImage() : alpha.copy(place);
        if (!opacity.isNull() && !isBlank(opacity)) {
            image.setAlphaChannel(opacity);
        } else if (mask.rect().contains(place)) {
            // white is transparent
            for (int y = 0; y < height; ++y) {
                for (int x = 0; x < width; ++x) {
                    if (qGray(mask.pixel(place.x() + x, place.y() + y)) > 127) {
                        image.setPixel(x, y, 0);
                    }
                }
            }
        }
        images.append(image);
    }
    return images;
}

OpenDclPicture decodePicture(const Sexp& node) {
    if (const Sexp* list = field(node, "IMAGE-LIST")) {
        QVector<QImage> images = decodeImageList(*list);
        if (images.isEmpty()) return OpenDclPicture();
        return {images.first(), images.first()};
    }
    return bitmap(QImage::fromData(octetsField(node, "DATA")));
}

OpenDclPicture readPicture(const QString& file) {
    QImage image(file);
    return image.hasAlphaChannel() ? OpenDclPicture{image, image}
                                   : bitmap(image);
}

QImage greyed(const QImage& image, const QPalette& palette) {
    // The dark parts only, in grey, over a light copy a pixel lower.
    QImage shape = image.convertToFormat(QImage::Format_ARGB32);
    QImage light = shape;
    QRgb shadow = palette.color(QPalette::Dark).rgb();
    QRgb glow = palette.color(QPalette::Light).rgb();
    for (int y = 0; y < shape.height(); ++y) {
        auto* dark = reinterpret_cast<QRgb*>(shape.scanLine(y));
        auto* bright = reinterpret_cast<QRgb*>(light.scanLine(y));
        for (int x = 0; x < shape.width(); ++x) {
            int alpha = qAlpha(dark[x]) * (255 - qGray(dark[x])) / 255;
            dark[x] = (shadow & 0xffffff) | (uint(alpha) << 24);
            bright[x] = (glow & 0xffffff) | (uint(alpha) << 24);
        }
    }
    QImage result(image.size(), QImage::Format_ARGB32_Premultiplied);
    result.fill(Qt::transparent);
    QPainter painter(&result);
    painter.drawImage(1, 1, light);
    painter.drawImage(0, 0, shape);
    painter.end();
    return result;
}

} // namespace clautolisp
