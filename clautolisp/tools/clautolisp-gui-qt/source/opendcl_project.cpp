#include "opendcl_project.hpp"

#include <QStringList>

#include <stdexcept>

namespace clautolisp {

namespace {

// The value after KEYWORD in the property list that follows a node's tag.
const Sexp* field(const SexpList& node, const char* keyword) {
    for (size_t i = 1; i + 1 < node.size(); i += 2) {
        if (node[i].type() == Sexp::Type::Keyword &&
            node[i].asKeyword() == keyword) {
            return &node[i + 1];
        }
    }
    return nullptr;
}

const SexpList& listField(const SexpList& node, const char* keyword) {
    static const SexpList empty;
    const Sexp* value = field(node, keyword);
    return value && value->type() == Sexp::Type::List ? value->asList() : empty;
}

QString textField(const SexpList& node, const char* keyword) {
    const Sexp* value = field(node, keyword);
    return value ? decodeText(*value) : QString();
}

const SexpList& nodeOf(const Sexp& form, const char* tag) {
    if (form.type() != Sexp::Type::List || form.asList().empty() ||
        form.asList()[0].type() != Sexp::Type::Keyword ||
        form.asList()[0].asKeyword() != tag) {
        throw std::runtime_error(std::string("expected a node ") + tag);
    }
    return form.asList();
}

OpenDclObject decodeObject(const SexpList& node) {
    OpenDclObject object;
    if (const Sexp* type = field(node, "TYPE")) {
        object.type = type->type() == Sexp::Type::Keyword
            ? QString::fromStdString(type->asKeyword())
            : type->type() == Sexp::Type::Integer
                ? QString::number(type->asInt()) : QString();
    }
    object.name = textField(node, "NAME");
    for (const Sexp& item : listField(node, "PROPERTIES")) {
        if (item.type() == Sexp::Type::List && item.asList().size() == 2) {
            object.set(decodeText(item.asList()[0]), item.asList()[1]);
        }
    }
    for (const Sexp& item : listField(node, "EVENTS")) {
        if (item.type() == Sexp::Type::List && item.asList().size() == 2 &&
            !decodeText(item.asList()[1]).isEmpty()) {
            QString name = decodeText(item.asList()[0]);
            object.events.insert(name.toLower(), name);
        }
    }
    if (const Sexp* images = field(node, "IMAGE-LIST")) {
        object.images = decodeImageList(*images);
    }
    return object;
}

QColor autocadColor(int index) {
    static const QRgb first[] = {
        qRgb(0, 0, 0), qRgb(255, 0, 0), qRgb(255, 255, 0), qRgb(0, 255, 0),
        qRgb(0, 255, 255), qRgb(0, 0, 255), qRgb(255, 0, 255),
        qRgb(255, 255, 255), qRgb(128, 128, 128), qRgb(192, 192, 192)};
    if (index < 10) return QColor(first[index]);
    if (index >= 250) {
        static const int grey[] = {51, 91, 132, 173, 214, 255};
        int g = grey[index - 250];
        return QColor(g, g, g);
    }
    // 24 hues, 15 degrees apart; for each, five values, pure then half as pure.
    static const int value[] = {255, 165, 127, 76, 38};
    int v = value[index % 10 / 2];
    return QColor::fromHsv((index / 10 - 1) * 15, index % 2 ? 128 : 255, v);
}

} // namespace

QString decodeText(const Sexp& form) {
    return form.type() == Sexp::Type::String
        ? QString::fromStdString(form.asString()) : QString();
}

bool isTrue(const Sexp& form) {
    switch (form.type()) {
        case Sexp::Type::Nil: return false;
        case Sexp::Type::Bool: return form.asBool();
        case Sexp::Type::List: return !form.asList().empty();
        default: return true;
    }
}

QColor openDclColor(long long value, const QPalette& palette) {
    if (value >= 0x80000000LL) value -= 0x100000000LL;  // unsigned in the file
    if (value > 256) {
        return QColor(value & 255, (value >> 8) & 255, (value >> 16) & 255);
    }
    if (value == 256) return autocadColor(7);           // ByLayer
    if (value >= 0) return autocadColor(static_cast<int>(value));
    switch (value) {
        case -24: return QColor();
        case -22: case -23: return QColor(33, 40, 48);  // the drawing
        case -21: return palette.color(QPalette::Light);
        case -19: return palette.color(QPalette::ButtonText);
        case -18:
            return palette.color(QPalette::Disabled, QPalette::WindowText);
        case -17: return palette.color(QPalette::Dark);
        case -16: return palette.color(QPalette::Button);
        case -15: return palette.color(QPalette::HighlightedText);
        case -14: case -3: return palette.color(QPalette::Highlight);
        case -10: return palette.color(QPalette::HighlightedText);
        case -13: return palette.color(QPalette::Mid);
        case -9: return palette.color(QPalette::Text);
        case -8: case -7: return palette.color(QPalette::WindowText);
        case -6: return palette.color(QPalette::Base);
        default: return palette.color(QPalette::Window);
    }
}

bool OpenDclObject::has(const QString& property) const {
    return properties.contains(property.toLower());
}

long long OpenDclObject::integer(const QString& property,
                                 long long fallback) const {
    auto it = properties.find(property.toLower());
    if (it == properties.end()) return fallback;
    const Sexp& value = it.value().value;
    if (value.type() == Sexp::Type::Integer) return value.asInt();
    if (value.type() == Sexp::Type::Double) {
        return static_cast<long long>(value.asDouble());
    }
    return fallback;
}

bool OpenDclObject::flag(const QString& property, bool fallback) const {
    auto it = properties.find(property.toLower());
    return it == properties.end() ? fallback : isTrue(it.value().value);
}

QString OpenDclObject::text(const QString& property) const {
    auto it = properties.find(property.toLower());
    return it == properties.end() ? QString() : decodeText(it.value().value);
}

QStringList OpenDclObject::texts(const QString& property) const {
    QStringList result;
    auto it = properties.find(property.toLower());
    if (it != properties.end() &&
        it.value().value.type() == Sexp::Type::List) {
        for (const Sexp& item : it.value().value.asList()) {
            result << decodeText(item);
        }
    }
    return result;
}

QColor OpenDclObject::color(const QString& property,
                            const QPalette& palette) const {
    return openDclColor(integer(property, -24), palette);
}

void OpenDclObject::set(const QString& property, const Sexp& value) {
    auto it = properties.find(property.toLower());
    if (it == properties.end()) {
        properties.insert(property.toLower(), {property, value});
    } else {
        it.value().value = value;
    }
}

QString OpenDclObject::eventName(const QString& event) const {
    return events.value(event.toLower());
}

OpenDclProject decodeOpenDclProject(const Sexp& tree) {
    OpenDclProject project;
    const SexpList& root = nodeOf(tree, "PROJECT");
    project.name = textField(root, "NAME");
    for (const Sexp& item : listField(root, "FORMS")) {
        const SexpList& node = nodeOf(item, "FORM");
        OpenDclFormSpec form;
        form.itself = decodeObject(node);
        form.id = textField(node, "ID");
        form.parent = textField(node, "PARENT");
        if (const Sexp* index = field(node, "TAB-INDEX")) {
            if (index->type() == Sexp::Type::Integer) {
                form.tabIndex = static_cast<int>(index->asInt());
            }
        }
        for (const Sexp& part : listField(node, "CONTROLS")) {
            const SexpList& child = nodeOf(part, "CONTROL");
            OpenDclObject control = decodeObject(child);
            if (const Sexp* id = field(child, "ID")) {
                if (id->type() == Sexp::Type::Integer) control.id = id->asInt();
            }
            form.controls.append(control);
        }
        project.forms.append(form);
    }
    for (const Sexp& item : listField(root, "PICTURES")) {
        const Sexp* id = field(nodeOf(item, "PICTURE"), "ID");
        if (id && id->type() == Sexp::Type::Integer) {
            project.pictures.insert(id->asInt(), decodePicture(item));
        }
    }
    return project;
}

} // namespace clautolisp
