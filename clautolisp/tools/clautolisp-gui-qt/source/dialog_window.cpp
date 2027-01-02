#include "dialog_window.hpp"
#include "opendcl_project.hpp"
#include "slide.hpp"

#include <QBoxLayout>
#include <QCheckBox>
#include <QButtonGroup>
#include <QComboBox>
#include <QDialogButtonBox>
#include <QFormLayout>
#include <QFrame>
#include <QKeyEvent>
#include <QGroupBox>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMouseEvent>
#include <QPushButton>
#include <QRadioButton>
#include <QSignalBlocker>
#include <QSlider>
#include <QVBoxLayout>

#include <QPainter>
#include <QPixmap>

namespace clautolisp {

namespace {

QString attrAsString(const Tile& t, const QString& name, const QString& fallback = QString()) {
    auto it = t.attributes.find(name);
    if (it == t.attributes.end()) return fallback;
    return it.value().toString();
}

bool attrAsBool(const Tile& t, const QString& name) {
    auto it = t.attributes.find(name);
    if (it == t.attributes.end()) return false;
    QVariant v = it.value();
    if (v.typeId() == QMetaType::Bool) return v.toBool();
    return v.toString() == "t" || v.toString() == "true";
}

int attrAsInt(const Tile& t, const QString& name, int fallback) {
    bool number = false;
    const int value = static_cast<int>(attrAsString(t, name).toDouble(&number));
    return number ? value : fallback;
}

QStringList attrAsItems(const Tile& t) {
    const QString text = attrAsString(t, "list");
    return text.isEmpty() ? QStringList() : text.split('\n');
}

// WIDGET under its label, when it has one.
QWidget* labelled(const QString& label, QWidget* widget) {
    if (label.isEmpty()) return widget;
    auto* container = new QWidget;
    auto* layout = new QVBoxLayout(container);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->addWidget(new QLabel(label));
    layout->addWidget(widget);
    return container;
}

} // namespace

DialogWindow::DialogWindow(long long id, const Tile& root,
                           ActionEmitter actionFn, DoneEmitter doneFn,
                           QWidget* parent)
    : QDialog(parent), id_(id),
      actionFn_(std::move(actionFn)), doneFn_(std::move(doneFn)) {
    setWindowTitle(attrAsString(root, "label", "Dialog"));
    auto* layout = new QVBoxLayout(this);
    for (const auto& child : root.children) {
        if (auto* widget = buildTile(child)) {
            layout->addWidget(widget);
        }
    }
}

QWidget* DialogWindow::buildTile(const Tile& tile) {
    const QString& type = tile.type;
    if (type == "TEXT") {
        auto* text = new QLabel(attrAsString(tile, "value", attrAsString(tile, "label")));
        text->setObjectName(tile.key);
        return text;
    }
    if (type == "SPACER") {
        auto* w = new QWidget;
        w->setMinimumHeight(8);
        return w;
    }
    if (type == "BUTTON") {
        auto* btn = new QPushButton(attrAsString(tile, "label", tile.key));
        btn->setObjectName(tile.key);
        QString key = tile.key;
        connect(btn, &QPushButton::clicked, this, [this, key, tile]() {
            leaveEdits();
            actionFn_(key, "1", "selected");
            if (attrAsBool(tile, "is_default")) doneFn_(1);
            else if (attrAsBool(tile, "is_cancel")) doneFn_(0);
        });
        return btn;
    }
    if (type == "EDIT-BOX" || type == "EDIT_BOX") {
        auto* container = new QWidget;
        auto* layout = new QFormLayout(container);
        auto* edit = new QLineEdit(attrAsString(tile, "value"));
        edit->setObjectName(tile.key);
        QString key = tile.key;
        // Its action is called when the box is left, or by RETURN.
        edit->installEventFilter(this);
        layout->addRow(attrAsString(tile, "label", tile.key), edit);
        return container;
    }
    if (type == "TOGGLE") {
        auto* box = new QCheckBox(attrAsString(tile, "label", tile.key));
        box->setObjectName(tile.key);
        box->setChecked(attrAsString(tile, "value") == "1");
        QString key = tile.key;
        connect(box, &QCheckBox::toggled, this, [this, key](bool on) {
            actionFn_(key, on ? "1" : "0", "selected");
        });
        return box;
    }
    if (type == "LIST-BOX" || type == "LIST_BOX") {
        auto* list = new QListWidget;
        list->setObjectName(tile.key);
        QString key = tile.key;
        list->addItems(attrAsItems(tile));
        if (attrAsBool(tile, "multiple_select")) {
            list->setSelectionMode(QAbstractItemView::ExtendedSelection);
        }
        choose(list, attrAsString(tile, "value"));
        connect(list, &QListWidget::itemSelectionChanged, this, [this, key, list]() {
            actionFn_(key, chosen(list), "selected");
        });
        // the first of the two clicks has chosen the item
        connect(list, &QListWidget::itemDoubleClicked, this, [this, key, list]() {
            actionFn_(key, chosen(list), "double-click");
        });
        return labelled(attrAsString(tile, "label"), list);
    }
    if (type == "POPUP-LIST" || type == "POPUP_LIST") {
        auto* combo = new QComboBox;
        combo->setObjectName(tile.key);
        combo->addItems(attrAsItems(tile));
        if (combo->count()) combo->setCurrentIndex(attrAsInt(tile, "value", 0));
        QString key = tile.key;
        connect(combo, qOverload<int>(&QComboBox::currentIndexChanged),
                this, [this, key](int row) {
                    actionFn_(key, QString::number(row), "selected");
                });
        const QString label = attrAsString(tile, "label");
        if (label.isEmpty()) return combo;
        auto* container = new QWidget;
        auto* layout = new QFormLayout(container);
        layout->addRow(label, combo);
        return container;
    }
    if (type == "RADIO-BUTTON") {
        auto* button = new QRadioButton(attrAsString(tile, "label", tile.key));
        button->setObjectName(tile.key);
        button->setChecked(attrAsString(tile, "value") == "1");
        if (cluster_) cluster_->addButton(button);
        QString key = tile.key;
        // only the one that is chosen calls its action, not the one it replaces
        connect(button, &QRadioButton::toggled, this, [this, key](bool on) {
            if (on) actionFn_(key, "1", "selected");
        });
        return button;
    }
    if (type == "SLIDER") {
        auto* slider = new QSlider(
            attrAsString(tile, "layout").compare("vertical", Qt::CaseInsensitive) == 0
                ? Qt::Vertical : Qt::Horizontal);
        slider->setObjectName(tile.key);
        slider->setRange(attrAsInt(tile, "min_value", 0), attrAsInt(tile, "max_value", 10000));
        const int range = slider->maximum() - slider->minimum();
        slider->setSingleStep(attrAsInt(tile, "small_increment", qMax(1, range / 100)));
        slider->setPageStep(attrAsInt(tile, "big_increment", qMax(1, range / 10)));
        slider->setValue(attrAsInt(tile, "value", slider->minimum()));
        QString key = tile.key;
        connect(slider, &QSlider::valueChanged, this, [this, key, slider](int value) {
            actionFn_(key, QString::number(value), slider->isSliderDown() ? "dragging" : "selected");
        });
        connect(slider, &QSlider::sliderReleased, this, [this, key, slider]() {
            actionFn_(key, QString::number(slider->value()), "selected");
        });
        return labelled(attrAsString(tile, "label"), slider);
    }
    if (type == "IMAGE" || type == "IMAGE-BUTTON" || type == "IMAGE_BUTTON") {
        // Render the image as a QLabel holding a pixmap. The
        // image is sized from the tile's width / height attrs (or
        // a default 100x60 placeholder); paintImage() draws the
        // primitives onto it later.
        int width = 100, height = 60;
        bool ok = false;
        if (tile.attributes.contains("width")) {
            int w = tile.attributes.value("width").toInt(&ok);
            if (ok && w > 0) width = w * 6;  // DCL units -> pixels
        }
        if (tile.attributes.contains("height")) {
            int h = tile.attributes.value("height").toInt(&ok);
            if (ok && h > 0) height = h * 12;
        }
        auto* label = new QLabel;
        label->setObjectName(tile.key);
        QPixmap pm(width, height);
        const int color = attrAsInt(tile, "color", 0);
        pm.fill(color > 0 && color < 256 ? openDclColor(color, palette()) : QColor(Qt::black));
        label->setPixmap(pm);
        label->setFixedSize(width, height);
        if (type != "IMAGE") {
            label->setProperty("pressed", true);
            label->installEventFilter(this);
        }
        return label;
    }
    if (type.contains("RADIO-")) {      // a row or a column, boxed or not
        auto* container = type.startsWith("BOXED")
            ? static_cast<QWidget*>(new QGroupBox(attrAsString(tile, "label")))
            : new QWidget;
        container->setObjectName(tile.key);
        QBoxLayout* layout = type.endsWith("ROW")
            ? static_cast<QBoxLayout*>(new QHBoxLayout(container))
            : new QVBoxLayout(container);
        // one of all its buttons is chosen, also of those in a row inside
        QButtonGroup* outer = cluster_;
        cluster_ = new QButtonGroup(container);
        for (const auto& child : tile.children) {
            if (auto* widget = buildTile(child)) layout->addWidget(widget);
        }
        cluster_ = outer;
        choose(container, attrAsString(tile, "value"));
        return container;
    }
    if (type == "ROW" || type == "BOXED-ROW" || type == "BOXED_ROW") {
        auto* container = (type == "ROW")
            ? static_cast<QWidget*>(new QWidget)
            : static_cast<QWidget*>(new QGroupBox(attrAsString(tile, "label")));
        auto* layout = new QHBoxLayout(container);
        for (const auto& child : tile.children) {
            if (auto* widget = buildTile(child)) layout->addWidget(widget);
        }
        return container;
    }
    if (type == "COLUMN" || type == "BOXED-COLUMN" || type == "BOXED_COLUMN") {
        auto* container = (type == "COLUMN")
            ? static_cast<QWidget*>(new QWidget)
            : static_cast<QWidget*>(new QGroupBox(attrAsString(tile, "label")));
        auto* layout = new QVBoxLayout(container);
        for (const auto& child : tile.children) {
            if (auto* widget = buildTile(child)) layout->addWidget(widget);
        }
        return container;
    }
    if (type == "OK-CANCEL" || type == "OK_CANCEL" ||
        type == "OK-ONLY" || type == "OK_ONLY" ||
        type == "OK-CANCEL-HELP" || type == "OK_CANCEL_HELP") {
        auto* box = new QDialogButtonBox;
        auto* ok = box->addButton(QDialogButtonBox::Ok);
        connect(ok, &QPushButton::clicked, this, [this]() {
            leaveEdits();
            actionFn_("accept", "1", "selected");
            doneFn_(1);
        });
        if (type != "OK-ONLY" && type != "OK_ONLY") {
            auto* cancel = box->addButton(QDialogButtonBox::Cancel);
            connect(cancel, &QPushButton::clicked, this, [this]() {
                actionFn_("cancel", "0", "selected");
                doneFn_(0);
            });
        }
        if (type == "OK-CANCEL-HELP" || type == "OK_CANCEL_HELP") {
            auto* help = box->addButton(QDialogButtonBox::Help);
            connect(help, &QPushButton::clicked, this, [this]() {
                actionFn_("help", "0", "selected");
            });
        }
        return box;
    }
    // Fallback: render as a placeholder label.
    return new QLabel(QStringLiteral("[%1 %2]").arg(type, tile.key));
}

QString DialogWindow::chosen(const QListWidget* list) {
    QStringList rows;
    for (int row = 0; row < list->count(); ++row) {
        if (list->item(row)->isSelected()) rows << QString::number(row);
    }
    return rows.join(' ');
}

void DialogWindow::choose(QWidget* widget, const QString& value) {
    if (auto* list = qobject_cast<QListWidget*>(widget)) {
        list->clearSelection();
        for (const QString& row : value.split(' ', Qt::SkipEmptyParts)) {
            if (auto* item = list->item(row.toInt())) {
                list->setCurrentItem(item, QItemSelectionModel::Select);
            }
        }
    } else if (!value.isEmpty()) {      // the key of a button of a radio cluster
        for (auto* button : widget->findChildren<QRadioButton*>()) {
            if (button->objectName() == value) {
                const QSignalBlocker blocker(button);
                button->setChecked(true);
            }
        }
    }
}

void DialogWindow::leaveEdit(QLineEdit* edit) {
    if (!edit->isModified() || edit->objectName().isEmpty()) return;
    edit->setModified(false);
    actionFn_(edit->objectName(), edit->text(), "changed");
}

void DialogWindow::leaveEdits() {
    for (auto* edit : findChildren<QLineEdit*>()) leaveEdit(edit);
}

bool DialogWindow::eventFilter(QObject* object, QEvent* event) {
    if (auto* edit = qobject_cast<QLineEdit*>(object)) {
        if (event->type() == QEvent::FocusOut) {
            leaveEdit(edit);
        } else if (event->type() == QEvent::KeyPress) {
            const int key = static_cast<QKeyEvent*>(event)->key();
            if (key == Qt::Key_Return || key == Qt::Key_Enter) {
                // RETURN calls the action of the box, and presses no button
                actionFn_(edit->objectName(), edit->text(), "selected");
                return true;
            }
        }
    }
    auto* image = qobject_cast<QLabel*>(object);
    if (image && image->property("pressed").toBool() && image->isEnabled() &&
        event->type() == QEvent::MouseButtonPress) {
        const QPoint at = static_cast<QMouseEvent*>(event)->position().toPoint();
        leaveEdits();
        actionFn_(image->objectName(), QString("%1 %2").arg(at.x()).arg(at.y()), "picked");
        return true;
    }
    return QDialog::eventFilter(object, event);
}

void DialogWindow::setTileValue(const QString& key, const QString& value) {
    if (auto* widget = findChild<QWidget*>(key)) {
        // a value put by the program calls no action
        const QSignalBlocker blocker(widget);
        if (auto* edit = qobject_cast<QLineEdit*>(widget)) edit->setText(value);
        else if (auto* box = qobject_cast<QCheckBox*>(widget)) box->setChecked(value == "1");
        else if (auto* button = qobject_cast<QRadioButton*>(widget)) button->setChecked(value == "1");
        else if (auto* slider = qobject_cast<QSlider*>(widget)) slider->setValue(value.toInt());
        else if (auto* combo = qobject_cast<QComboBox*>(widget)) combo->setCurrentIndex(value.toInt());
        else if (auto* label = qobject_cast<QLabel*>(widget)) label->setText(value);
        else choose(widget, value);
    }
}

void DialogWindow::populateList(const QString& key, int operation, int index,
                                 const QStringList& items) {
    auto* widget = findChild<QWidget*>(key);
    if (!widget) return;
    const QSignalBlocker blocker(widget);
    if (auto* list = qobject_cast<QListWidget*>(widget)) {
        switch (operation) {
            case 1:
                if (index >= 0 && index < list->count() && !items.isEmpty()) {
                    list->item(index)->setText(items.first());
                }
                break;
            case 2:
                list->addItems(items);
                break;
            default:
                list->clear();
                list->addItems(items);
                break;
        }
        return;
    }
    if (auto* combo = qobject_cast<QComboBox*>(widget)) {
        switch (operation) {
            case 1:
                if (index >= 0 && index < combo->count() && !items.isEmpty()) {
                    combo->setItemText(index, items.first());
                }
                break;
            case 2:
                combo->addItems(items);
                break;
            default:
                combo->clear();
                combo->addItems(items);
                break;
        }
        return;
    }
}

namespace {
QColor aciToRgb(int aci) {
    // Minimal 8-colour AutoCAD ACI mapping. Anything else falls
    // back to a neutral grey so unknown indices still render.
    switch (aci) {
        case 0: return Qt::black;
        case 1: return Qt::red;
        case 2: return Qt::yellow;
        case 3: return Qt::green;
        case 4: return Qt::cyan;
        case 5: return Qt::blue;
        case 6: return Qt::magenta;
        case 7: return Qt::white;
        case 8: return QColor(128, 128, 128);
        case 9: return QColor(192, 192, 192);
        default: return QColor(128, 128, 128);
    }
}
} // namespace

void DialogWindow::paintImage(const QString& key,
                               const SexpList& primitives) {
    auto* widget = findChild<QWidget*>(key);
    auto* label = qobject_cast<QLabel*>(widget);
    if (!label) return;
    QPixmap pm = label->pixmap();
    if (pm.isNull()) {
        pm = QPixmap(label->size());
        pm.fill(Qt::black);
    }
    QPainter p(&pm);
    for (const auto& prim : primitives) {
        if (prim.type() != Sexp::Type::List) continue;
        const auto& items = prim.asList();
        if (items.empty()) continue;
        if (items[0].type() != Sexp::Type::Keyword) continue;
        const std::string& tag = items[0].asKeyword();
        if (tag == "FILL" && items.size() >= 6) {
            int x = items[1].asInt(), y = items[2].asInt();
            int w = items[3].asInt(), h = items[4].asInt();
            int c = items[5].asInt();
            p.fillRect(x, y, w, h, aciToRgb(c));
        } else if (tag == "VECTOR" && items.size() >= 6) {
            int x1 = items[1].asInt(), y1 = items[2].asInt();
            int x2 = items[3].asInt(), y2 = items[4].asInt();
            int c = items[5].asInt();
            p.setPen(aciToRgb(c));
            p.drawLine(x1, y1, x2, y2);
        } else if (tag == "SLIDE") {
            // A slide file, or "library(slide)". Without it there is
            // an empty frame, so that the user knows a slide was requested.
            if (items.size() >= 5) {
                int x = items[1].asInt(), y = items[2].asInt();
                int w = items[3].asInt(), h = items[4].asInt();
                if (items.size() >= 6) {
                    if (auto slide = Slide::readNamed(decodeText(items[5]))) {
                        // the background of a tile is black
                        slide->draw(p, slide->fit(QRect(x, y, w, h)),
                                    [this](int number) {
                                        return openDclColor(number, palette());
                                    });
                        continue;
                    }
                }
                p.setPen(Qt::white);
                p.drawRect(x, y, w - 1, h - 1);
                p.drawText(x + 2, y + 12, "[slide]");
            }
        }
    }
    p.end();
    label->setPixmap(pm);
}

void DialogWindow::setTileMode(const QString& key, int mode) {
    if (auto* widget = findChild<QWidget*>(key)) {
        // mode 0 = enabled, 1 = disabled, 2 = focus, 3 = select all
        widget->setEnabled(mode != 1);
        if (mode == 2) widget->setFocus();
    }
}

} // namespace clautolisp
