#include "opendcl_lists.hpp"
#include "opendcl_colors.hpp"
#include "opendcl_form.hpp"

#include <QFontDatabase>
#include <QPainter>
#include <QScrollBar>
#include <QStyledItemDelegate>
#include <QVBoxLayout>

#include <algorithm>
#include <stdexcept>
#include <utility>

namespace clautolisp {

// ---- The widgets ------------------------------------------------------------

namespace {

const int indentRole = Qt::UserRole + 1;

// Items that are not all at the same distance from the edge.
class IndentDelegate : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    void paint(QPainter* painter, const QStyleOptionViewItem& option,
               const QModelIndex& index) const override {
        QStyleOptionViewItem moved(option);
        moved.rect.adjust(index.data(indentRole).toInt(), 0, 0, 0);
        QStyledItemDelegate::paint(painter, moved, index);
    }
};

} // namespace

ComboBox::ComboBox(QWidget* parent) : QComboBox(parent) {
    connect(this, &QComboBox::currentIndexChanged, this,
            [this]() { updateImages(); });
}

void ComboBox::showPopup() {
    if (dropDown) dropDown();
    QComboBox::showPopup();
    if (topIndex >= 0 && topIndex < count()) {
        view()->scrollTo(model()->index(topIndex, modelColumn(), rootModelIndex()),
                         QAbstractItemView::PositionAtTop);
    }
    topIndex = -1;
}

void ComboBox::hidePopup() {
    QComboBox::hidePopup();
    if (closed) closed();
}

void ComboBox::setItems(const QStringList& items) {
    // The program often fills the list when it appears: have it appear again, at
    // its new size.
    bool open = view()->isVisible();
    QString text = isEditable() ? currentText() : QString();
    places_.clear();
    if (open) hidePopup();
    clear();
    addItems(items);
    setCurrentIndex(-1);
    if (isEditable()) setEditText(text);
    if (open) QComboBox::showPopup();
}

void ComboBox::showColors(const QList<long long>& colors) {
    setIconSize(QSize(16, 12));
    for (int i = 0; i < count() && i < colors.size(); ++i) {
        QPixmap picture(iconSize());
        // ByLayer and ByBlock have no colour of their own
        bool none = colors[i] == 0 || colors[i] == 256;
        picture.fill(none ? QColor(Qt::white)
                          : openDclColor(colors[i], palette()));
        QPainter painter(&picture);
        painter.setPen(Qt::black);
        painter.drawRect(0, 0, picture.width() - 1, picture.height() - 1);
        painter.end();
        setItemIcon(i, QIcon(picture));
    }
}

void ComboBox::showLineweights(const QList<long long>& weights) {
    setIconSize(QSize(32, 12));
    for (int i = 0; i < count() && i < weights.size(); ++i) {
        QPixmap picture(iconSize());
        picture.fill(Qt::transparent);
        // as thick as on a screen of 96 dots an inch
        int thick = static_cast<int>(
            qBound(1LL, qRound64(weights[i] * 96 / 2540.0), 10LL));
        QPainter painter(&picture);
        painter.fillRect(0, (picture.height() - thick) / 2, picture.width(),
                         thick, palette().color(QPalette::Text));
        painter.end();
        setItemIcon(i, QIcon(picture));
    }
}

QPixmap layerPicture(const ComboBox::Layer& layer) {
    QPixmap picture(44, 14);
    picture.fill(Qt::transparent);
    QPainter painter(&picture);
    painter.setPen(Qt::black);
    painter.setBrush(layer.color);
    painter.drawRect(0, 0, 13, 13);
    painter.setRenderHint(QPainter::Antialiasing);
    const QColor sun(240, 190, 0), cold(70, 120, 200), dark(120, 130, 150);
    // a lamp
    painter.setPen(QPen(Qt::black, 0.7));
    painter.setBrush(layer.off ? dark : sun);
    painter.drawEllipse(QRectF(17.5, 0.5, 9, 9));
    painter.setBrush(Qt::gray);
    painter.drawRect(QRectF(20, 9.5, 4, 3.5));
    // the sun, or a snowflake
    painter.setPen(QPen(layer.frozen ? cold : sun, 1.3));
    for (int ray = 0; ray < (layer.frozen ? 6 : 8); ++ray) {
        painter.save();
        painter.translate(37, 7);
        painter.rotate(ray * (layer.frozen ? 60 : 45));
        painter.drawLine(QPointF(0, 0), QPointF(0, -6));
        if (layer.frozen) {
            painter.drawLine(QPointF(0, -3.5), QPointF(-1.8, -5.3));
            painter.drawLine(QPointF(0, -3.5), QPointF(1.8, -5.3));
        }
        painter.restore();
    }
    if (!layer.frozen) {
        painter.setPen(QPen(Qt::white, 1));
        painter.setBrush(sun);
        painter.drawEllipse(QPointF(37, 7), 3.6, 3.6);
    }
    return picture;
}

std::optional<ComboBox::Layer> decodeLayer(const Sexp& state,
                                           const QPalette& palette) {
    if (state.type() != Sexp::Type::List || state.asList().size() != 3) {
        return std::nullopt;
    }
    const SexpList& parts = state.asList();
    QColor color;
    if (parts[0].type() == Sexp::Type::List) {
        const SexpList& rgb = parts[0].asList();
        if (rgb.size() != 3) return std::nullopt;
        auto part = [&rgb](size_t i) {
            return static_cast<int>(qBound(
                0LL, static_cast<long long>(rgb[i].asInt()), 255LL));
        };
        color = QColor(part(0), part(1), part(2));
    } else {
        color = openDclColor(parts[0].asInt(), palette);
    }
    return ComboBox::Layer{color, isTrue(parts[1]), isTrue(parts[2])};
}

void ComboBox::showLayers(const QList<std::optional<Layer>>& layers) {
    setIconSize(QSize(44, 14));
    for (int i = 0; i < count() && i < layers.size(); ++i) {
        if (layers[i]) setItemIcon(i, QIcon(layerPicture(*layers[i])));
    }
}

void ComboBox::showImages(const QVector<QImage>& images,
                          const QVector<ImagePlace>& places) {
    if (images.isEmpty()) return;
    images_ = images;
    places_ = places;
    setIconSize(images.first().size());
    if (!dynamic_cast<IndentDelegate*>(itemDelegate())) {
        setItemDelegate(new IndentDelegate(this));
    }
    for (int i = 0; i < count() && i < places.size(); ++i) {
        setItemData(i, qBound(0, places[i].indent, 1000), indentRole);
    }
    updateImages();
}

void ComboBox::updateImages() {
    for (int i = 0; i < count() && i < places_.size(); ++i) {
        QImage image = images_.value(i == currentIndex()
                                         ? places_[i].whenSelected
                                         : places_[i].image);
        QPixmap picture = QPixmap::fromImage(image);
        if (picture.isNull()) {         // keep its place
            picture = QPixmap(iconSize());
            picture.fill(Qt::transparent);
        }
        setItemIcon(i, QIcon(picture));
    }
}

SimpleCombo::SimpleCombo(QWidget* parent)
    : QWidget(parent), line(new QLineEdit(this)), list(new QListWidget(this)) {
    auto* layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);
    layout->addWidget(line);
    layout->addWidget(list);
    setFocusPolicy(Qt::StrongFocus);
    list->setFocusPolicy(Qt::NoFocus);
    setFocusProxy(line);
}

void ListBox::showEvent(QShowEvent* event) {
    QListWidget::showEvent(event);
    if (QListWidgetItem* top = item(topIndex)) {
        doItemsLayout();
        scrollToItem(top, QAbstractItemView::PositionAtTop);
    }
    topIndex = -1;
}

QAbstractItemView* listOf(QWidget* widget) {
    if (auto* combo = dynamic_cast<ComboBox*>(widget)) return combo->view();
    if (auto* simple = dynamic_cast<SimpleCombo*>(widget)) return simple->list;
    return dynamic_cast<ListBox*>(widget);
}

QLineEdit* editOf(QWidget* widget) {
    if (auto* combo = dynamic_cast<ComboBox*>(widget)) return combo->lineEdit();
    if (auto* simple = dynamic_cast<SimpleCombo*>(widget)) return simple->line;
    return nullptr;
}

// ---- FormPane: making them --------------------------------------------------

void FormPane::makeComboBox(Control& control) {
    Control* self = &control;
    long long style = control.spec.integer("ComboBoxStyle");
    QLineEdit* line = nullptr;
    if (style == 1 || style == 9) {
        auto* simple = new SimpleCombo(this);
        connect(simple->list, &QListWidget::itemSelectionChanged, this,
                [this, self, simple]() {
            if (quiet_ || simple->list->selectedItems().isEmpty()) return;
            QListWidgetItem* item = simple->list->selectedItems().first();
            simple->line->setText(item->text());
            selected(*self, {simple->list->row(item)});
        });
        // What has the focus and the keys is the edit box.
        simple->line->installEventFilter(this);
        control.widget = simple;
        line = simple->line;
    } else {
        auto* combo = new ComboBox(this);
        combo->setInsertPolicy(QComboBox::NoInsert);
        combo->setEditable(style == 0);
        if (combo->isEditable()) combo->setCompleter(nullptr);
        combo->setSizeAdjustPolicy(
            QComboBox::AdjustToMinimumContentsLengthWithIcon);
        combo->dropDown = [this, self]() { userEvent(*self, "DropDown"); };
        connect(combo, &QComboBox::activated, this, [this, self](int index) {
            if (index < self->spec.texts("List").size()) selected(*self, {index});
            else chooseOtherColor(*self);
        });
        control.widget = combo;
        line = combo->lineEdit();
    }
    if (line) {
        connect(line, &QLineEdit::textEdited, this,
                [this, self](const QString& text) { typed(*self, text); });
    }
}

void FormPane::makeListBox(Control& control) {
    Control* self = &control;
    auto* list = new ListBox(this);
    list->setTextElideMode(Qt::ElideNone);
    list->setEditTriggers(QAbstractItemView::NoEditTriggers);
    list->setContextMenuPolicy(Qt::CustomContextMenu);
    connect(list, &QListWidget::itemSelectionChanged, this,
            [this, self, list]() {
        if (quiet_) return;
        QList<int> rows;
        for (QListWidgetItem* item : list->selectedItems()) {
            rows.append(list->row(item));
        }
        std::sort(rows.begin(), rows.end());
        selected(*self, rows);
    });
    connect(list, &QListWidget::itemDoubleClicked, this,
            [this, self](QListWidgetItem* item) {
        if (self->spec.type == "DWG-LIST") drawingListDoubleClicked(*self, item);
        else userEvent(*self, "DblClicked");
    });
    connect(list, &QListWidget::customContextMenuRequested, this,
            [this, self]() { userEvent(*self, "RightClick"); });
    control.widget = list;
}

// ---- FormPane: from the program ---------------------------------------------

void FormPane::applyList(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* combo = dynamic_cast<ComboBox*>(control.widget);
    auto* simple = dynamic_cast<SimpleCombo*>(control.widget);
    auto* box = dynamic_cast<ListBox*>(control.widget);
    QListWidget* list = simple ? simple->list : box;
    QLineEdit* line = editOf(control.widget);
    if (key == "list") {
        QStringList items = spec.texts("List");
        control.spec.set("Selection", Sexp::makeNil());
        if (combo) {
            combo->setItems(items);
            // This one is only here: the program does not see it in its list.
            if (spec.integer("ComboBoxStyle") == 4) combo->addItem("Select Color...");
        } else {
            list->clear();
            list->addItems(items);
        }
    } else if (key == "itemimages" && combo) {
        QVector<ComboBox::ImagePlace> places;
        const Sexp images = spec.properties.value("itemimages").value;
        for (const Sexp& item : images.asList()) {
            const SexpList& parts = item.asList();
            auto part = [&parts](size_t i, int none) {
                return i < parts.size() ? static_cast<int>(parts[i].asInt()) : none;
            };
            places.append({part(0, -1), part(1, -1), part(2, 0)});
        }
        combo->showImages(spec.images, places);
    } else if (spec.type == "DWG-LIST" &&
               (key == "itemdata" || key == "rowheight")) {
        decorateDrawings(control);
    } else if (key == "itemdata" && combo) {
        QList<long long> data;
        auto value = spec.properties.constFind("itemdata");
        for (const Sexp& item : value->value.asList()) {
            data.append(item.asInt());
        }
        long long style = spec.integer("ComboBoxStyle");
        if (style == 4) combo->showColors(data);
        else if (style == 5) combo->showLineweights(data);
    } else if (key == "layerstates" && combo) {
        QList<std::optional<ComboBox::Layer>> layers;
        const Sexp states = spec.properties.value("layerstates").value;
        for (const Sexp& state : states.asList()) {
            layers.append(decodeLayer(state, combo->palette()));
        }
        combo->showLayers(layers);
    } else if (key == "selection") {
        applySelection(control);
    } else if (key == "text" && line) {
        limitText(line, spec, spec.text("Text"));
        line->setText(spec.text("Text"));
    } else if (key == "textlimit" && line) {
        limitText(line, spec, line->text());
    } else if (key == "dropdownheight" && combo) {
        int row = qMax(1, combo->fontMetrics().height());
        int height = static_cast<int>(spec.integer("DropdownHeight"));
        combo->setMaxVisibleItems(height > 0 ? qMax(1, height / row) : 10);
    } else if (key == "selectionstyle" && box) {
        static const QAbstractItemView::SelectionMode modes[] = {
            QAbstractItemView::SingleSelection,
            QAbstractItemView::ExtendedSelection,
            QAbstractItemView::MultiSelection};
        box->setSelectionMode(modes[qBound(0LL, spec.integer("SelectionStyle"),
                                           2LL)]);
    } else if ((key == "multicolumn" || key == "columnwidth" ||
                key == "vscrollbar" || key == "disablenoscroll") && box) {
        bool columns = spec.flag("MultiColumn");
        box->setWrapping(columns);
        box->setResizeMode(columns ? QListView::Adjust : QListView::Fixed);
        box->setGridSize(columns
            ? QSize(qMax(1, static_cast<int>(spec.integer("ColumnWidth", 100))),
                    box->fontMetrics().height() + 2)
            : QSize());
        box->setHorizontalScrollBarPolicy(columns ? Qt::ScrollBarAsNeeded
                                                  : Qt::ScrollBarAlwaysOff);
        box->setVerticalScrollBarPolicy(
            columns || !spec.flag("VScrollBar", true) ? Qt::ScrollBarAlwaysOff
            : spec.flag("DisableNoScroll") ? Qt::ScrollBarAlwaysOn
                                           : Qt::ScrollBarAsNeeded);
    }
}

void FormPane::applySelection(Control& control) {
    QList<int> rows;
    auto value = control.spec.properties.constFind("selection");
    if (value != control.spec.properties.constEnd()) {
        for (const Sexp& index : value->value.asList()) {
            rows.append(static_cast<int>(index.asInt()));
        }
    }
    if (auto* combo = dynamic_cast<ComboBox*>(control.widget)) {
        QString text = combo->currentText();
        combo->setCurrentIndex(rows.isEmpty() ? -1 : rows.first());
        // what is typed stays when nothing is selected
        if (rows.isEmpty() && combo->isEditable()) combo->setEditText(text);
        return;
    }
    auto* list = static_cast<QListWidget*>(listOf(control.widget));
    list->clearSelection();
    if (rows.isEmpty()) return;
    list->setCurrentRow(rows.first(), QItemSelectionModel::NoUpdate);
    for (int row : rows) {
        if (QListWidgetItem* item = list->item(row)) item->setSelected(true);
    }
}

// ---- FormPane: from the user ------------------------------------------------

void FormPane::selected(Control& control, const QList<int>& indices) {
    SexpList rows, before;
    for (int index : indices) rows.push_back(Sexp::makeInt(index));
    auto known = control.spec.properties.constFind("selection");
    if (known != control.spec.properties.constEnd()) {
        before = known->value.asList();
    }
    bool same = std::equal(rows.begin(), rows.end(), before.begin(), before.end(),
                           [](const Sexp& a, const Sexp& b) {
                               return a.asInt() == b.asInt();
                           });
    if (same) return;
    int index = indices.isEmpty() ? -1 : indices.first();
    Sexp text = Sexp::makeString(
        control.spec.texts("List").value(index).toStdString());
    userChanged(control, "Selection",
                rows.empty() ? Sexp::makeNil() : Sexp::makeList(rows));
    if (!dynamic_cast<ListBox*>(control.widget)) {
        userChanged(control, "Text", text);
    }
    if (control.spec.integer("SelectionStyle") == 0) {
        userEvent(control, "SelChanged", {Sexp::makeInt(index), text});
    } else {
        userEvent(control, "SelChanged",
                  {Sexp::makeInt(indices.size()), Sexp::makeString("")});
    }
}

// The last item of a combo box of colours: any other colour, which becomes an item.
void FormPane::chooseOtherColor(Control& control) {
    auto* combo = static_cast<ComboBox*>(control.widget);
    const bool wasQuiet = std::exchange(quiet_, true);
    applySelection(control);            // what is shown meanwhile, or if cancelled
    quiet_ = wasQuiet;
    auto data = [&control]() {
        const auto known = control.spec.properties.constFind("itemdata");
        return known == control.spec.properties.constEnd() ||
                       known->value.type() != Sexp::Type::List
                   ? SexpList() : known->value.asList();
    };
    CadColor now;
    const SexpList colors = data();
    if (const size_t i = static_cast<size_t>(combo->currentIndex());
        i < colors.size()) {
        now.index = static_cast<int>(colors[i].asInt());
    }
    Control* self = &control;
    chooseColor(combo, now, false, [=](std::optional<CadColor> color) {
        if (!color) return;
        SexpList colors = data();
        int index = 0;
        for (const Sexp& other : colors) {
            if (other.asInt() == color->index) break;
            ++index;
        }
        if (index == static_cast<int>(colors.size())) {
            SexpList items;
            for (const QString& item : self->spec.texts("List")) {
                items.push_back(Sexp::makeString(item.toStdString()));
            }
            if (items.size() != colors.size()) return;  // the program has its own
            items.push_back(Sexp::makeString(nameOf(*color).toStdString()));
            colors.push_back(Sexp::makeInt(color->index));
            const Sexp selection = self->spec.properties.value("selection").value;
            userChanged(*self, "List", Sexp::makeList(std::move(items)));
            userChanged(*self, "ItemData", Sexp::makeList(std::move(colors)));
            const bool wasQuiet = std::exchange(quiet_, true);
            applyList(*self, "list");
            applyList(*self, "itemdata");
            self->spec.set("Selection", selection);
            quiet_ = wasQuiet;
        }
        {
            const bool wasQuiet = std::exchange(quiet_, true);
            combo->setCurrentIndex(index);
            quiet_ = wasQuiet;
        }
        selected(*self, {index});
    });
}

void FormPane::typed(Control& control, const QString& text) {
    // What is typed is no item, even when one is the same.
    auto known = control.spec.properties.constFind("selection");
    if (known != control.spec.properties.constEnd() &&
        !known->value.asList().empty()) {
        userChanged(control, "Selection", Sexp::makeNil());
        bool wasQuiet = quiet_;
        quiet_ = true;
        if (auto* simple = dynamic_cast<SimpleCombo*>(control.widget)) {
            simple->list->clearSelection();
        }
        quiet_ = wasQuiet;
    }
    Sexp value = Sexp::makeString(text.toStdString());
    userChanged(control, "Text", value);
    userEvent(control, "EditChanged", {value});
}

// ---- FormPane: functions ----------------------------------------------------

Sexp FormPane::call(long long cid, const QString& function,
                    const SexpList& arguments) {
    if (cid == 0 && function == "Fonts") {
        SexpList names;
        for (const QString& name : QFontDatabase::families()) {
            // @ marks the fonts of Windows for vertical writing
            if (!name.startsWith('@')) {
                names.push_back(Sexp::makeString(name.toStdString()));
            }
        }
        return Sexp::makeList(std::move(names));
    }
    if (cid == 0) return callForm(function, arguments);
    Control* control = find(cid);
    if (control && function.startsWith("Control-")) {
        return callControl(*control, function, arguments);
    }
    if (control && control->spec.type == "PICTURE-BOX") {
        return callPictureBox(*control, function.section('-', 1).toLower(),
                              arguments);
    }
    if (control && isCadView(control->spec.type)) {
        return callCadView(*control, function.section('-', 1).toLower(),
                           arguments);
    }
    if (control && (control->spec.type == "LIST-VIEW" ||
                    control->spec.type == "BLOCK-LIST")) {
        return callListView(*control, function.section('-', 1).toLower(),
                            arguments);
    }
    if (control && control->spec.type == "GRID") {
        return callGrid(*control, function.section('-', 1).toLower(),
                        arguments);
    }
    if (control && control->spec.type == "TREE") {
        return callTree(*control, function.section('-', 1).toLower(),
                        arguments);
    }
    if (control && control->spec.type == "FILE-EXPLORER") {
        return callFileExplorer(*control, function.section('-', 1).toLower(),
                                arguments);
    }
    if (control && control->spec.type == "TEXT-BOX") {
        return callTextBox(*control, function.section('-', 1).toLower(),
                           arguments);
    }
    if (control && control->spec.type == "HTML") {
        return callHtml(*control, function.section('-', 1).toLower(),
                        arguments);
    }
    if (control && control->spec.type == "ANIMATION") {
        return callAnimation(*control, function.section('-', 1).toLower(),
                             arguments);
    }
    if (control && isValueControl(control->spec.type)) {
        return callValueControl(*control, function.section('-', 1).toLower(),
                                arguments);
    }
    if (control && control->spec.type == "CALENDAR") {
        return callCalendar(*control, function.section('-', 1).toLower(),
                            arguments);
    }
    if (control && control->spec.type == "OPTION-LIST") {
        return callOptionList(*control, function.section('-', 1).toLower(),
                              arguments);
    }
    if (control && control->spec.type == "TAB-STRIP") {
        return callTabStrip(*control, function.section('-', 1).toLower(),
                            arguments);
    }
    QAbstractItemView* view = control ? listOf(control->widget) : nullptr;
    if (!view) throw std::invalid_argument("no such function");
    QString name = function.section('-', 1).toLower();
    auto* combo = dynamic_cast<ComboBox*>(control->widget);
    auto* box = dynamic_cast<ListBox*>(control->widget);
    QLineEdit* line = editOf(control->widget);
    QAbstractItemModel* model = combo ? combo->model() : view->model();
    int count = model->rowCount();
    auto argument = [&arguments](size_t i) {
        return i < arguments.size() ? static_cast<int>(arguments[i].asInt()) : -1;
    };
    auto valid = [count](int row) { return row >= 0 && row < count; };
    int first = argument(0);

    if (name == "gettopindex") {
        int waiting = combo ? combo->topIndex : box ? box->topIndex : -1;
        if (count == 0) return Sexp::makeInt(-1);
        if (waiting >= 0) return Sexp::makeInt(waiting);
        if (!view->isVisible()) {
            return Sexp::makeInt(combo ? qMax(0, combo->currentIndex()) : 0);
        }
        QModelIndex top = view->indexAt(QPoint(1, 1));
        return Sexp::makeInt(top.isValid() ? top.row() : 0);
    }
    if (name == "settopindex") {
        if (!valid(first)) return Sexp::makeNil();
        if (view->isVisible()) {
            view->scrollTo(model->index(first, 0),
                           QAbstractItemView::PositionAtTop);
        } else if (combo) {
            combo->topIndex = first;
        } else if (box) {
            box->topIndex = first;
        }
        return Sexp::makeBool(true);
    }
    if (!box && name == "getdroppedwidth") {
        int width = control->widget->width();
        return Sexp::makeInt(combo ? qMax(width, view->minimumWidth()) : width);
    }
    if (!box && name == "setdroppedwidth") {
        if (combo) view->setMinimumWidth(qMax(0, first));
        return Sexp::makeBool(true);
    }
    if (!box && name == "geteditsel") {
        if (!line) return Sexp::makeNil();
        int start = line->hasSelectedText() ? line->selectionStart()
                                            : line->cursorPosition();
        int end = start + static_cast<int>(line->selectedText().size());
        return Sexp::makeList({Sexp::makeInt(end), Sexp::makeInt(start)});
    }
    if (!box && name == "seteditsel") {
        if (!line) return Sexp::makeNil();
        int end = argument(1);
        int length = static_cast<int>(line->text().size());
        if (end < 0 || end > length) end = length;
        if (first < 0) line->deselect();
        else line->setSelection(qMin(first, end), qAbs(end - first));
        return Sexp::makeBool(true);
    }
    if (!box && name == "clearedit") {
        if (line && line->hasSelectedText()) {
            line->del();                // says textEdited
        }
        return Sexp::makeBool(true);
    }
    if (box && (name == "getfocusindex" || name == "getanchorindex")) {
        return Sexp::makeInt(box->currentRow());
    }
    if (box && (name == "setfocusindex" || name == "setanchorindex")) {
        if (!valid(first)) return Sexp::makeNil();
        box->setCurrentRow(first, QItemSelectionModel::NoUpdate);
        return Sexp::makeBool(true);
    }
    if (box && name == "hitpointtest") {
        QPoint point(first, argument(1));
        int nearest = -1, best = 0;
        for (int row = 0; row < count; ++row) {
            QRect where = box->visualItemRect(box->item(row));
            int dx = qMax(0, qMax(where.left() - point.x(),
                                  point.x() - where.right()));
            int dy = qMax(0, qMax(where.top() - point.y(),
                                  point.y() - where.bottom()));
            // a point beside the items is on the row at its height
            int far = dy * 10000 + dx;
            if (nearest < 0 || far < best) {
                nearest = row;
                best = far;
            }
        }
        return Sexp::makeInt(nearest);
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
