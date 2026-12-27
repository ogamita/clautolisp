#pragma once
//
// An OpenDCL project as the runtime sends it with :project-load. The tree is
// described in autolisp-opendcl/documentation/project-file.org.

#include "opendcl_images.hpp"
#include "sexp.hpp"

#include <QColor>
#include <QHash>
#include <QPalette>
#include <QString>
#include <QVector>

namespace clautolisp {

// A form or a control: what they have in common.
struct OpenDclObject {
    QString type;                       // "TEXT-BUTTON", "MODAL", ...
    long long id = 0;                   // 0 for a form
    QString name;

    bool has(const QString& property) const;
    long long integer(const QString& property, long long fallback = 0) const;
    bool flag(const QString& property, bool fallback = false) const;
    QString text(const QString& property) const;
    QStringList texts(const QString& property) const;
    // The value of a colour property; invalid when it is transparent.
    QColor color(const QString& property, const QPalette& palette) const;

    void set(const QString& property, const Sexp& value);
    // The name to send for an event, empty when the project has no handler.
    QString eventName(const QString& event) const;

    struct Property { QString name; Sexp value; };
    QHash<QString, Property> properties;    // by lower-case name
    QHash<QString, QString> events;         // lower-case name -> name
    QVector<QImage> images;                 // its image list
};

struct OpenDclFormSpec {
    OpenDclObject itself;
    QString id;
    QString parent;
    int tabIndex = -1;
    QVector<OpenDclObject> controls;
};

struct OpenDclProject {
    QString name;
    QVector<OpenDclFormSpec> forms;
    OpenDclPictures pictures;
};

// Throws std::runtime_error when TREE is not a project.
OpenDclProject decodeOpenDclProject(const Sexp& tree);

QString decodeText(const Sexp& form);       // a string, or empty
bool isTrue(const Sexp& form);
// An OpenDCL colour: system colours below 0, AutoCAD colours up to 256, red,
// green and blue above. Invalid for -24, transparent.
QColor openDclColor(long long value, const QPalette& palette);

} // namespace clautolisp
