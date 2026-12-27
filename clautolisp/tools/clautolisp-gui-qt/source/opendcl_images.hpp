#pragma once
//
// The images of an OpenDCL project: its pictures, and the image lists of its
// controls. See autolisp-opendcl/documentation/project-file.org, "Images".

#include "sexp.hpp"

#include <QHash>
#include <QImage>
#include <QPalette>
#include <QVector>

namespace clautolisp {

struct OpenDclPicture {
    QImage plain;                       // null when there is nothing to show
    QImage seeThrough;                  // with its transparent parts
    bool isNull() const { return plain.isNull(); }
};

using OpenDclPictures = QHash<long long, OpenDclPicture>;

// The images of NODE, (:image-list ...); a null image for each that cannot be
// read.
QVector<QImage> decodeImageList(const Sexp& node);
// The picture of NODE, (:picture ...). Metafiles are null.
OpenDclPicture decodePicture(const Sexp& node);
// That of a file, of any kind Qt can read; null when it cannot.
OpenDclPicture readPicture(const QString& file);

// IMAGE as Windows shows it in what is disabled.
QImage greyed(const QImage& image, const QPalette& palette);

} // namespace clautolisp
