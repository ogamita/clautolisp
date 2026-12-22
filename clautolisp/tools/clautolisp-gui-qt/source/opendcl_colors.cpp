// opendcl_colors.cpp -- see opendcl_colors.hpp.

#include "opendcl_colors.hpp"
#include "opendcl_project.hpp"

#include <QColorDialog>
#include <QDialog>
#include <QDialogButtonBox>
#include <QHBoxLayout>
#include <QHelpEvent>
#include <QLabel>
#include <QLineEdit>
#include <QMouseEvent>
#include <QPainter>
#include <QPushButton>
#include <QStringList>
#include <QToolTip>
#include <QVBoxLayout>

#include <utility>

namespace clautolisp {

namespace {

const char* const names[] = {"ByBlock", "Red", "Yellow", "Green", "Cyan", "Blue",
                             "Magenta", "White"};
const int side = 14;                    // of a square
const int gap = 6;                      // between the three parts of the table

QColor shown(const CadColor& color, const QPalette& palette) {
    if (color.index < 0) return color.trueColor;
    // ByLayer and ByBlock have no colour of their own
    return color.index == 0 || color.index == 256
               ? QColor(Qt::white) : openDclColor(color.index, palette);
}

} // namespace

QString nameOf(const CadColor& color) {
    if (color.index < 0) {
        return QString("%1,%2,%3").arg(color.trueColor.red())
            .arg(color.trueColor.green()).arg(color.trueColor.blue());
    }
    if (color.index == 256) return "ByLayer";
    if (color.index < 8) return names[color.index];
    return QString("Color %1").arg(color.index);
}

std::optional<CadColor> colorNamed(const QString& text, bool trueColors) {
    QString wanted = text.trimmed();
    if (!wanted.compare("ByLayer", Qt::CaseInsensitive)) return CadColor{256, {}};
    for (int i = 0; i < 8; ++i) {
        if (!wanted.compare(names[i], Qt::CaseInsensitive)) return CadColor{i, {}};
    }
    const QStringList parts = wanted.split(',');
    if (trueColors && parts.size() == 3) {
        int values[3];
        for (int i = 0; i < 3; ++i) {
            bool ok = false;
            values[i] = parts[i].trimmed().toInt(&ok);
            if (!ok || values[i] < 0 || values[i] > 255) return std::nullopt;
        }
        return CadColor{-1, QColor(values[0], values[1], values[2])};
    }
    if (wanted.startsWith("Color ", Qt::CaseInsensitive)) wanted.remove(0, 6);
    bool ok = false;
    const int index = wanted.toInt(&ok);
    if (!ok || index < 0 || index > 256) return std::nullopt;
    return CadColor{index, {}};
}

// ---- The table --------------------------------------------------------------

// First 10 to 249: a column for each hue, the pure ones from dark to light above,
// the pale ones from light to dark below. Then 1 to 9, then the greys, 250 to 255.

ColorTable::ColorTable(QWidget* parent) : QWidget(parent) {
    setFixedSize(sizeHint());
}

QSize ColorTable::sizeHint() const {
    return QSize(24 * side + 1, 12 * side + 2 * gap + 1);
}

QRect ColorTable::placeOf(int index) const {
    int column, row, down = 0;
    if (index >= 10 && index < 250) {
        const int shade = index % 10;
        column = index / 10 - 1;
        row = shade % 2 ? 5 + shade / 2 : 4 - shade / 2;
    } else if (index >= 1 && index < 10) {
        column = index - 1;
        row = 10;
        down = gap;
    } else if (index >= 250 && index < 256) {
        column = index - 250;
        row = 11;
        down = 2 * gap;
    } else {
        return QRect();
    }
    return QRect(column * side, row * side + down, side, side);
}

int ColorTable::at(QPoint place) const {
    for (int i = 1; i < 256; ++i) {
        if (placeOf(i).contains(place)) return i;
    }
    return -1;
}

void ColorTable::show(int index) {
    marked_ = index;
    update();
}

void ColorTable::paintEvent(QPaintEvent*) {
    QPainter painter(this);
    for (int i = 1; i < 256; ++i) {
        painter.setPen(palette().color(QPalette::Mid));
        painter.setBrush(openDclColor(i, palette()));
        painter.drawRect(placeOf(i));
    }
    const QRect marked = placeOf(marked_);
    if (marked.isValid()) {
        painter.setBrush(Qt::NoBrush);
        painter.setPen(QPen(Qt::white, 1));
        painter.drawRect(marked.adjusted(1, 1, -1, -1));
        painter.setPen(QPen(Qt::black, 1));
        painter.drawRect(marked);
        painter.drawRect(marked.adjusted(2, 2, -2, -2));
    }
}

void ColorTable::mousePressEvent(QMouseEvent* event) {
    const int index = at(event->position().toPoint());
    if (event->button() == Qt::LeftButton && index > 0 && chosen) chosen(index);
}

void ColorTable::mouseDoubleClickEvent(QMouseEvent* event) {
    mousePressEvent(event);
    if (event->button() == Qt::LeftButton &&
        at(event->position().toPoint()) > 0 && taken) {
        taken();
    }
}

bool ColorTable::event(QEvent* event) {
    if (event->type() != QEvent::ToolTip) return QWidget::event(event);
    auto* help = static_cast<QHelpEvent*>(event);
    const int index = at(help->pos());
    if (index > 0) QToolTip::showText(help->globalPos(), nameOf({index, {}}), this);
    else QToolTip::hideText();
    return true;
}

// ---- The dialog -------------------------------------------------------------

void chooseColor(QWidget* parent, const CadColor& now, bool trueColors,
                 std::function<void(std::optional<CadColor>)> then) {
    auto* dialog = new QDialog(parent);
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setWindowTitle("Select Color");
    auto* table = new ColorTable;
    table->setObjectName("colors");
    auto* byLayer = new QPushButton("ByLayer");
    auto* byBlock = new QPushButton("ByBlock");
    auto* line = new QLineEdit;
    line->setObjectName("color");
    auto* sample = new QLabel;
    sample->setFixedSize(3 * side, 2 * side);
    sample->setAutoFillBackground(true);
    sample->setFrameShape(QFrame::Box);
    auto* buttons = new QDialogButtonBox(QDialogButtonBox::Ok |
                                         QDialogButtonBox::Cancel);
    QPushButton* take = buttons->button(QDialogButtonBox::Ok);
    for (QPushButton* button : {byLayer, byBlock}) button->setAutoDefault(false);

    auto* choice = new QHBoxLayout;
    choice->addWidget(new QLabel("Color:"));
    choice->addWidget(line, 1);
    choice->addWidget(sample);
    auto* special = new QHBoxLayout;
    special->addWidget(byLayer);
    special->addWidget(byBlock);
    special->addStretch(1);
    if (trueColors) {
        auto* more = new QPushButton("True Color...");
        more->setAutoDefault(false);
        special->addWidget(more);
        QObject::connect(more, &QPushButton::clicked, dialog, [dialog, line]() {
            const auto first = colorNamed(line->text(), true);
            auto* picker = new QColorDialog(
                first ? shown(*first, dialog->palette()) : QColor(Qt::white), dialog);
            picker->setAttribute(Qt::WA_DeleteOnClose);
            QObject::connect(picker, &QColorDialog::colorSelected, line,
                             [line](const QColor& color) {
                line->setText(nameOf({-1, color}));
            });
            picker->open();
        });
    }
    auto* layout = new QVBoxLayout(dialog);
    layout->addWidget(table, 0, Qt::AlignHCenter);
    layout->addLayout(special);
    layout->addLayout(choice);
    layout->addWidget(buttons);

    // The text says which one is chosen; all the rest follows it.
    QObject::connect(line, &QLineEdit::textChanged, dialog,
                     [=](const QString& text) {
        const auto color = colorNamed(text, trueColors);
        take->setEnabled(color.has_value());
        table->show(color ? color->index : -1);
        QPalette colors = sample->palette();
        colors.setColor(QPalette::Window,
                        color ? shown(*color, dialog->palette())
                              : dialog->palette().color(QPalette::Window));
        sample->setPalette(colors);
    });
    table->chosen = [line](int index) { line->setText(nameOf({index, {}})); };
    table->taken = [dialog]() { dialog->accept(); };
    QObject::connect(byLayer, &QPushButton::clicked, line,
                     [line]() { line->setText("ByLayer"); });
    QObject::connect(byBlock, &QPushButton::clicked, line,
                     [line]() { line->setText("ByBlock"); });
    QObject::connect(buttons, &QDialogButtonBox::accepted, dialog, &QDialog::accept);
    QObject::connect(buttons, &QDialogButtonBox::rejected, dialog, &QDialog::reject);
    QObject::connect(dialog, &QDialog::finished, parent,
                     [line, trueColors, then = std::move(then)](int result) {
        then(result == QDialog::Accepted ? colorNamed(line->text(), trueColors)
                                         : std::nullopt);
    });
    line->setText(nameOf(now));
    line->selectAll();
    line->setFocus();
    dialog->open();
}

} // namespace clautolisp
