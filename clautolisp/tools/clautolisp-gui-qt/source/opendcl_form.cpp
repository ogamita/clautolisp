#include "opendcl_form.hpp"
#include "opendcl_blocks.hpp"
#include "opendcl_browser.hpp"
#include "opendcl_drag.hpp"
#include "opendcl_files.hpp"
#include "opendcl_choices.hpp"
#include "opendcl_lists.hpp"
#include "opendcl_pictures.hpp"

#include <QCheckBox>
#include <QCloseEvent>
#include <QGroupBox>
#include <QHBoxLayout>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QPushButton>
#include <QRadioButton>
#include <QRegularExpression>
#include <QScreen>
#include <QTabWidget>
#include <QTextOption>
#include <QTimer>
#include <QValidator>

namespace clautolisp {

namespace {

Sexp textForm(const QString& text) {
    return Sexp::makeString(text.toStdString());
}

QString unixLines(QString text) {
    return text.replace("\r\n", "\n");
}

QString windowsLines(QString text) {
    return text.replace("\n", "\r\n");
}

// The check box of OpenDCL shows three states, but a click only ever checks or
// unchecks it.
class CheckBox : public QCheckBox {
public:
    using QCheckBox::QCheckBox;
protected:
    void nextCheckState() override {
        setCheckState(checkState() == Qt::Checked ? Qt::Unchecked
                                                  : Qt::Checked);
    }
};

// The predefined filters of text boxes that restrict the characters.
class Filter : public QValidator {
public:
    Filter(int style, QObject* parent) : QValidator(parent), style_(style) {}
    State validate(QString& text, int&) const override {
        static const QRegularExpression angle("^[-+0-9.,dDrRgGnNsSeEwW'\" ]*$");
        static const QRegularExpression integer("^[-+]?[0-9]*$");
        static const QRegularExpression distance("^[-+0-9.,eE/'\" ]*$");
        static const QRegularExpression amount("^[0-9.]*$");
        static const QRegularExpression percentage("^[-+0-9.,eE/'\" ]*%?$");
        static const QRegularExpression symbol("^[^<>/\\\\\":;?*|,=`]*$");
        switch (style_) {
            case 1: return accept(angle, text);
            case 2: return accept(integer, text);
            case 3: return accept(distance, text);
            case 4: return accept(symbol, text);
            case 5: text = text.toUpper(); break;
            case 6: text = text.toLower(); break;
            case 9: return accept(amount, text);
            case 10: return accept(percentage, text);
            default: break;
        }
        return Acceptable;
    }
private:
    int style_;
    static State accept(const QRegularExpression& form, const QString& text) {
        return form.match(text).hasMatch() ? Acceptable : Invalid;
    }
};

struct GeometryName {
    const char* name;
    bool horizontal;
    int Axis::* value;
};

const GeometryName geometryNames[] = {
    {"Left", true, &Axis::lead},
    {"Top", false, &Axis::lead},
    {"Width", true, &Axis::size},
    {"Height", false, &Axis::size},
    {"LeftFromRight", true, &Axis::leadDistance},
    {"TopFromBottom", false, &Axis::leadDistance},
    {"RightFromRight", true, &Axis::trailDistance},
    {"BottomFromBottom", false, &Axis::trailDistance},
    {"UseLeftFromRight", true, &Axis::useLead},
    {"UseTopFromBottom", false, &Axis::useLead},
    {"UseRightFromRight", true, &Axis::useTrail},
    {"UseBottomFromBottom", false, &Axis::useTrail},
};

const GeometryName* geometryName(const QString& name) {
    for (const GeometryName& entry : geometryNames) {
        if (name.compare(entry.name, Qt::CaseInsensitive) == 0) return &entry;
    }
    return nullptr;
}

bool isLabelLike(const QString& type) { return type == "LABEL"; }

} // namespace

QValidator* makeFilter(int style, QObject* parent) {
    return new Filter(style, parent);
}

void limitText(QLineEdit* line, const OpenDclObject& spec,
               const QString& text) {
    int limit = static_cast<int>(spec.integer("TextLimit"));
    line->setMaxLength(qMax(limit > 0 ? limit : 32767,
                            static_cast<int>(text.size())));
}

// ---- Axis -------------------------------------------------------------------

void Axis::derive(int extent, const SplitterPosition& splitter) {
    int trail = lead + size;
    leadDistance = useLead > 2 ? lead - splitter(useLead)
                   : useLead == 2 ? lead - extent / 2 : extent - lead;
    trailDistance = useTrail <= 2 ? extent - trail
                    : downwards ? splitter(useTrail) - trail
                                : trail - splitter(useTrail);
}

void Axis::setLeadDistance(int value, int extent,
                           const SplitterPosition& splitter) {
    setLead(useLead > 2 ? splitter(useLead) + value
            : useLead == 2 ? extent / 2 + value : extent - value,
            extent, splitter);
}

void Axis::setTrailDistance(int value, int extent,
                            const SplitterPosition& splitter) {
    int trail = useTrail <= 2 ? extent - value
                : splitter(useTrail) + (downwards ? -value : value);
    size = trail - lead;
    derive(extent, splitter);
}

void Axis::place(int extent, const SplitterPosition& splitter) {
    int leadKept = leadDistance, trailKept = trailDistance;
    if (useLead != 0) {
        lead = useLead > 2 ? splitter(useLead) + leadKept
               : useLead == 2 ? extent / 2 + leadKept : extent - leadKept;
    }
    if (useTrail != 0) setTrailDistance(trailKept, extent, splitter);
    else derive(extent, splitter);
}

void Axis::setLead(int value, int extent, const SplitterPosition& splitter) {
    if (useTrail != 0) size += lead - value;
    lead = value;
    derive(extent, splitter);
}

void Axis::setSize(int value, int extent, const SplitterPosition& splitter) {
    if (useLead == 2) lead -= (value - size) / 2;
    size = value;
    derive(extent, splitter);
}

// ---- FormPane: making the controls ------------------------------------------

QStringList FormPane::controlTypes() {
    return {"LABEL", "TEXT-BUTTON", "FRAME", "TEXT-BOX", "CHECK-BOX",
            "OPTION-BUTTON", "TAB-STRIP", "COMBO-BOX", "LIST-BOX", "LIST-VIEW",
            "GRID", "TREE", "IMAGE-COMBO-BOX", "GRAPHIC-BUTTON", "PICTURE-BOX",
            "SPLITTER", "RECTANGLE", "SLIDER", "SCROLL-BAR", "SPIN-BUTTON",
            "ANGLE-SLIDER", "PROGRESS-BAR", "HYPERLINK", "CALENDAR",
            "OPTION-LIST", "SLIDE-VIEW", "HATCH",
            "DWG-PREVIEW", "DWG-LIST", "BLOCK-VIEW", "BLOCK-LIST",
            "HTML", "ANIMATION", "FILE-EXPLORER"};
}

FormPane::FormPane(long long fid, const OpenDclFormSpec& spec,
                   const OpenDclPictures& pictures, FormReporter& reporter,
                   QWidget* parent)
    : QWidget(parent), fid_(fid), spec_(spec), pictures_(pictures),
      reporter_(reporter) {
    start_ = new QWidget(this);
    start_->hide();
    dragging_ = new Dragging(this);
    const OpenDclObject& form = spec_.itself;
    resize(qMax(1, static_cast<int>(form.integer("Width", 200))),
           qMax(1, static_cast<int>(form.integer("Height", 100))));
    for (const OpenDclObject& object : spec_.controls) {
        auto control = std::make_unique<Control>();
        control->spec = object;
        for (const GeometryName& entry : geometryNames) {
            Axis& axis = entry.horizontal ? control->x : control->y;
            axis.*entry.value =
                static_cast<int>(object.integer(entry.name));
        }
        QSize size = automaticSize(*control);
        if (size.isValid()) {
            control->x.setSize(size.width(), width(), splitterPosition(true));
            control->y.setSize(size.height(), height(), splitterPosition(false));
        }
        makeWidget(*control);
        dragging_->watch(*control);
        QWidget* widget = control->widget;
        if (control->spec.type == "SPLITTER") {
            splitters_.push_back(control.get());
        }
        order_.push_back(control.get());
        controls_.push_back(std::move(control));
        // The first controls of a form are in front of the others, and the Tab
        // key goes through them in their order.
        widget->lower();
    }
    orderTabs();
    place();
    quiet_ = false;
}

void FormPane::makeWidget(Control& control) {
    const OpenDclObject& spec = control.spec;
    const QString& type = spec.type;
    Control* self = &control;
    if (type == "LABEL") {
        auto* label = new QLabel(this);
        label->setTextFormat(Qt::PlainText);
        label->setWordWrap(true);
        control.widget = label;
    } else if (type == "TEXT-BUTTON") {
        auto* button = new QPushButton(this);
        button->setAutoDefault(false);
        connect(button, &QPushButton::clicked, this,
                [this, self]() { userEvent(*self, "Clicked"); });
        control.widget = button;
    } else if (type == "FRAME") {
        auto* frame = new QGroupBox(this);
        frame->setAttribute(Qt::WA_TransparentForMouseEvents);
        control.widget = frame;
    } else if (type == "CHECK-BOX") {
        auto* box = new CheckBox(this);
        connect(box, &QCheckBox::clicked, this, [this, self, box]() {
            Sexp value = Sexp::makeInt(box->checkState() == Qt::Checked);
            userChanged(*self, "Value", value);
            userEvent(*self, "Clicked", {value});
        });
        control.widget = box;
    } else if (type == "OPTION-BUTTON") {
        auto* option = new QRadioButton(this);
        // The groups are not those of Qt: see optionClicked.
        option->setAutoExclusive(false);
        connect(option, &QRadioButton::clicked, this,
                [this, self]() { optionClicked(*self); });
        control.widget = option;
    } else if (type == "TEXT-BOX" && spec.integer("FilterStyle") == 8) {
        auto* text = new QPlainTextEdit(this);
        text->setTabChangesFocus(true);
        connect(text, &QPlainTextEdit::textChanged, this, [this, self, text]() {
            if (quiet_) return;
            Sexp value = textForm(windowsLines(text->toPlainText()));
            userChanged(*self, "Text", value);
            userEvent(*self, "EditChanged", {value});
        });
        control.widget = text;
    } else if (type == "TEXT-BOX") {
        auto* line = new QLineEdit(this);
        connect(line, &QLineEdit::textEdited, this,
                [this, self](const QString& text) {
            Sexp value = textForm(text);
            userChanged(*self, "Text", value);
            userEvent(*self, "EditChanged", {value});
        });
        connect(line, &QLineEdit::inputRejected, this, [this, self, line]() {
            if (line->text().size() >= line->maxLength()) {
                userEvent(*self, "MaxText");
            }
        });
        control.widget = line;
    } else if (type == "TAB-STRIP") {
        makeTabStrip(control);
    } else if (type == "CALENDAR") {
        makeCalendar(control);
    } else if (type == "OPTION-LIST") {
        makeOptionList(control);
    } else if (type == "COMBO-BOX" || type == "IMAGE-COMBO-BOX") {
        makeComboBox(control);
    } else if (type == "LIST-BOX") {
        makeListBox(control);
    } else if (type == "DWG-LIST") {
        makeDrawingList(control);
    } else if (type == "LIST-VIEW" || type == "BLOCK-LIST") {
        makeListView(control);
    } else if (type == "GRID") {
        makeGrid(control);
    } else if (type == "TREE") {
        makeTree(control);
    } else if (type == "GRAPHIC-BUTTON" || type == "PICTURE-BOX" ||
               type == "SPLITTER") {
        makePictureControl(control);
    } else if (isCadView(type)) {
        makeCadView(control);
    } else if (isValueControl(type)) {
        makeValueControl(control);
    } else if (type == "HTML") {
        makeHtml(control);
    } else if (type == "FILE-EXPLORER") {
        makeFileExplorer(control);
    } else if (type == "ANIMATION") {
        control.widget = new AnimationView(this);
    } else if (type == "RECTANGLE") {
        auto* frame = new QFrame(this);
        frame->setAttribute(Qt::WA_TransparentForMouseEvents);
        control.widget = frame;
    } else {
        // Not known here yet: show at least that there is something.
        auto* label = new QLabel(type.toLower(), this);
        label->setFrameShape(QFrame::Box);
        label->setAlignment(Qt::AlignCenter);
        label->setEnabled(false);
        control.widget = label;
        apply(control, "Visible");
        return;
    }
    control.widget->installEventFilter(this);
    if (!spec.eventName("MouseMove").isEmpty()) {
        control.widget->setMouseTracking(true);
        auto* area = qobject_cast<QAbstractScrollArea*>(control.widget);
        if (area && (type == "LIST-BOX" || type == "TEXT-BOX" ||
                     type == "DWG-LIST" || type == "HTML")) {
            area->viewport()->setMouseTracking(true);
            area->viewport()->installEventFilter(this);
        }
    }
    for (const char* name : {"ListViewStyle", "BlockListStyle", "ColumnHeader", "GridLines",
                             "RowHeader", "RowHeight", "AlternatingColor",
                             "ShowSelectAlways", "FullRowSelect",
                             "MultipleSelection", "EditLabels", "LabelWrap",
                             "HasLines", "Indent", "SingleClickExpand",
                             "IconXSpacing", "List", "ItemData", "Caption", "Text", "Value", "TabCaptionList",
                             "ButtonCaptionList", "CurrentSelection",
                             "Font", "ForeColor", "Justification", "ReadOnly",
                             "DropdownHeight", "SelectionStyle", "MultiColumn",
                             "TextLimit", "FilterStyle", "BorderStyle",
                             "MarginLeft", "HScrollBar", "VScrollBar",
                             "GraphicButtonStyle", "MouseOverPicture",
                             "EdgeStyle", "BackColor", "Picture",
                             "ToolTipMainText", "IsTabStop", "Enabled",
                             "Visible"}) {
        if (spec.has(name) || QString(name) == "Font") apply(control, name);
    }
    if (type == "PICTURE-BOX") applyColors(control);    // white if not said
    if (type == "OPTION-LIST") applyColors(control);    // transparent then
    if (isCadView(type)) {
        applyColors(control);
        apply(control, "BorderStyle");
        apply(control, "HatchScale");
    }
    if (type == "HTML") apply(control, "BorderStyle");
    if (type == "BLOCK-VIEW") apply(control, "RenderMode");
    if (type == "TAB-STRIP") {
        apply(control, "MinTabWidth");
        apply(control, "MultiRow");
    }
    if (type == "CALENDAR") apply(control, "MaxSelectCount");
    if (isValueControl(type)) {
        for (const char* name : {"Orientation", "SmallChange", "LargeChange",
                                 "ShowTicks", "TickFrequency", "SmoothProgress",
                                 "UseVisualStyle", "LegendType", "Hyperlink"}) {
            apply(control, name);
        }
    }
}

void FormPane::applyFont(Control& control) {
    const OpenDclObject& spec = control.spec;
    if (!spec.has("FontSize")) return;
    QFont font = QWidget::font();
    // The "Shell" fonts of Windows are names for that of its interface.
    QString family = spec.text("Font");
    if (!family.isEmpty() && !family.startsWith("MS Shell Dlg")) {
        font.setFamily(family);
    }
    int size = static_cast<int>(spec.integer("FontSize"));
    if (size < 0) font.setPixelSize(-size);
    else if (size > 0) font.setPointSize(size);
    font.setBold(spec.flag("FontBold"));
    font.setItalic(spec.flag("FontItalic"));
    font.setUnderline(spec.flag("FontUnderline"));
    font.setStrikeOut(spec.flag("FontStrikeout"));
    control.widget->setFont(font);
}

void FormPane::applyColors(Control& control) {
    QWidget* widget = control.widget;
    QPalette palette = QWidget::palette();
    bool edit = control.spec.type == "TEXT-BOX" ||
                control.spec.type == "LIST-BOX" ||
                control.spec.type == "DWG-LIST" ||
                control.spec.type == "LIST-VIEW" ||
                control.spec.type == "BLOCK-LIST" ||
                control.spec.type == "GRID" ||
                control.spec.type == "TREE" ||
                control.spec.type == "OPTION-LIST";
    if (control.spec.has("ForeColor")) {
        QColor color = control.spec.color("ForeColor", palette);
        if (color.isValid()) {
            // leave alone the colour of what is disabled
            for (auto group : {QPalette::Active, QPalette::Inactive}) {
                palette.setColor(group, edit ? QPalette::Text
                                             : QPalette::WindowText, color);
            }
        }
    } else if (control.spec.type == "HATCH") {
        palette.setColor(QPalette::WindowText, openDclColor(7, palette));
    }
    if (control.spec.has("BackColor")) {
        QColor color = control.spec.color("BackColor", QWidget::palette());
        if (color.isValid()) {
            palette.setColor(edit ? QPalette::Base : QPalette::Window, color);
        }
        else if (control.spec.type == "OPTION-LIST") {
            palette.setColor(QPalette::Base, Qt::transparent);
        }
        if (!edit) widget->setAutoFillBackground(color.isValid());
    } else if (isCadView(control.spec.type)) {
        palette.setColor(QPalette::Window, openDclColor(-22, palette));
        widget->setAutoFillBackground(true);
    } else if (control.spec.type == "PICTURE-BOX") {
        palette.setColor(QPalette::Window, Qt::white);
        widget->setAutoFillBackground(true);
    } else if (control.spec.type == "OPTION-LIST") {
        palette.setColor(QPalette::Base, Qt::transparent);
    }
    widget->setPalette(palette);
}

void FormPane::applyToolTip(Control& control) {
    QString title = control.spec.text("ToolTipTitle");
    QString main = unixLines(control.spec.text("ToolTipMainText"));
    if (title.isEmpty() && main.isEmpty()) {
        control.widget->setToolTip(QString());
        return;
    }
    QString html = title.isEmpty()
        ? QString() : "<b>" + title.toHtmlEscaped() + "</b><br>";
    html += main.toHtmlEscaped().replace("\n", "<br>");
    control.widget->setToolTip("<html>" + html + "</html>");
}

// Give the widget of CONTROL the value the property NAME has now.
void FormPane::apply(Control& control, const QString& name) {
    const OpenDclObject& spec = control.spec;
    QWidget* widget = control.widget;
    const QString key = name.toLower();
    const QString& type = spec.type;
    bool wasQuiet = quiet_;
    quiet_ = true;
    if (type == "COMBO-BOX" || type == "LIST-BOX" || type == "DWG-LIST" ||
        type == "IMAGE-COMBO-BOX") {
        applyList(control, key);
    } else if (type == "LIST-VIEW" || type == "BLOCK-LIST") {
        applyListView(control, key);
    } else if (type == "FILE-EXPLORER") {
        static_cast<FileExplorer*>(widget)->applyProperty(spec, key);
    } else if (type == "GRID") {
        applyGrid(control, key);
    } else if (type == "TREE") {
        applyTree(control, key);
    } else if (type == "GRAPHIC-BUTTON" || type == "PICTURE-BOX" ||
               type == "SPLITTER") {
        applyPicture(control, key);
    } else if (isCadView(type)) {
        applyCadView(control, key);
    } else if (isValueControl(type)) {
        applyValueControl(control, key);
    } else if (type == "TAB-STRIP") {
        applyTabs(control, key);
    } else if (type == "OPTION-LIST") {
        applyOptionList(control, key);
    } else if (type == "CALENDAR" && key == "maxselectcount") {
        static_cast<Calendar*>(widget)->setSeveral(
            spec.integer("MaxSelectCount", 1) > 1);
    }
    if (key == "visible") {
        widget->setVisible(spec.flag("Visible", true));
    } else if (!controlTypes().contains(type)) {
        // a stand-in has nothing else
    } else if (key == "enabled") {
        widget->setEnabled(spec.flag("Enabled", true));
    } else if (key == "caption") {
        QString caption = unixLines(spec.text("Caption"));
        if (auto* label = qobject_cast<QLabel*>(widget)) {
            // & marks the letter of a shortcut, && stands for itself
            caption.replace("&&", QChar(1)).remove('&').replace(QChar(1), "&");
            label->setText(caption);
        } else if (auto* button = qobject_cast<QAbstractButton*>(widget)) {
            button->setText(caption);
        } else if (auto* frame = qobject_cast<QGroupBox*>(widget)) {
            frame->setTitle(caption);
        }
    } else if (key == "text") {
        QString text = spec.text("Text");
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            limitText(line, spec, text);
            line->setText(text);
        } else if (auto* edit = qobject_cast<QPlainTextEdit*>(widget)) {
            edit->setPlainText(unixLines(text));
        }
    } else if (key == "textlimit") {
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            limitText(line, spec, line->text());
        }
    } else if (key == "value") {
        long long value = spec.integer("Value");
        if (auto* box = qobject_cast<QCheckBox*>(widget)) {
            box->setTristate(value == 2);
            box->setCheckState(value == 2 ? Qt::PartiallyChecked
                               : value ? Qt::Checked : Qt::Unchecked);
        } else if (auto* option = qobject_cast<QRadioButton*>(widget)) {
            option->setChecked(value != 0);
        }
    } else if (key == "readonly") {
        bool readOnly = spec.flag("ReadOnly");
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            line->setReadOnly(readOnly);
        } else if (auto* edit = qobject_cast<QPlainTextEdit*>(widget)) {
            edit->setReadOnly(readOnly);
        }
    } else if (key == "filterstyle") {
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            int style = static_cast<int>(spec.integer("FilterStyle"));
            line->setEchoMode(style == 7 ? QLineEdit::Password
                                         : QLineEdit::Normal);
            delete line->validator();
            if (style >= 1 && style <= 6) {
                line->setValidator(makeFilter(style, line));
            }
        }
    } else if (key == "justification") {
        static const Qt::Alignment sides[] = {
            Qt::AlignLeft, Qt::AlignHCenter, Qt::AlignRight};
        Qt::Alignment side = sides[qBound(0LL, spec.integer("Justification"),
                                          2LL)];
        if (auto* label = qobject_cast<QLabel*>(widget)) {
            label->setAlignment(side | Qt::AlignTop);
        } else if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            line->setAlignment(side | Qt::AlignVCenter);
        } else if (auto* edit = qobject_cast<QPlainTextEdit*>(widget)) {
            QTextOption option = edit->document()->defaultTextOption();
            option.setAlignment(side);
            edit->document()->setDefaultTextOption(option);
        }
    } else if (key == "borderstyle") {
        long long style = spec.integer("BorderStyle", isCadView(type) ? 2
                                                      : type == "HTML" ? 1 : 0);
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            line->setFrame(style != 0);
        } else if (auto* frame = qobject_cast<QFrame*>(widget)) {
            frame->setFrameStyle(
                style == 1 ? int(QFrame::StyledPanel) | int(QFrame::Sunken)
                : style == 2 ? int(QFrame::Panel) | int(QFrame::Sunken)
                : int(QFrame::NoFrame));
        }
    } else if (key == "marginleft" || key == "marginright") {
        if (auto* line = qobject_cast<QLineEdit*>(widget)) {
            line->setTextMargins(static_cast<int>(spec.integer("MarginLeft")),
                                 0,
                                 static_cast<int>(spec.integer("MarginRight")),
                                 0);
        }
    } else if (key == "hscrollbar" || key == "vscrollbar") {
        if (auto* edit = qobject_cast<QPlainTextEdit*>(widget)) {
            edit->setHorizontalScrollBarPolicy(
                spec.flag("HScrollBar") ? Qt::ScrollBarAsNeeded
                                        : Qt::ScrollBarAlwaysOff);
            edit->setLineWrapMode(spec.flag("HScrollBar")
                                      ? QPlainTextEdit::NoWrap
                                      : QPlainTextEdit::WidgetWidth);
            edit->setVerticalScrollBarPolicy(
                spec.flag("VScrollBar") ? Qt::ScrollBarAsNeeded
                                        : Qt::ScrollBarAlwaysOff);
        }
    } else if (key == "istabstop") {
        if (type != "TAB-STRIP" && !isLabelLike(type) && type != "FRAME" &&
            type != "SPLITTER" && type != "RECTANGLE" &&
            type != "SCROLL-BAR" && type != "ANIMATION" &&
            type != "PROGRESS-BAR" &&
            type != "HYPERLINK") {
            widget->setFocusPolicy(spec.flag("IsTabStop", true)
                                       ? Qt::StrongFocus : Qt::ClickFocus);
        }
    } else if (key == "dragndropallowdrop") {
        dragging_->apply(control);
    } else if (key.startsWith("font")) {
        applyFont(control);
    } else if (key == "forecolor" || key == "backcolor") {
        applyColors(control);
    } else if (key.startsWith("tooltip")) {
        applyToolTip(control);
    }
    quiet_ = wasQuiet;
}

void FormPane::addPage(FormPane* page) {
    page->setParent(this);
    pages_.append(page);
    if (!tabs_) {                       // a page without tabs is not visible
        page->hide();
        return;
    }
    quiet_ = true;
    int index = qMax(0, page->spec().tabIndex);
    while (tabs_->count() <= index) {
        addTab(tabs_, QString());
    }
    tabs_->widget(index)->layout()->addWidget(page);
    quiet_ = false;
}

// ---- FormPane: finding ------------------------------------------------------

Control* FormPane::find(long long cid) const {
    for (const auto& control : controls_) {
        if (control->spec.id == cid) return control.get();
    }
    return nullptr;
}

Control* FormPane::controlOf(QObject* widget) const {
    for (const auto& control : controls_) {
        if (control->widget == widget) return control.get();
        auto* simple = dynamic_cast<SimpleCombo*>(control->widget);
        if (simple && simple->line == widget) return control.get();
        // what a list view is made of
        if ((control->spec.type == "LIST-VIEW" ||
             control->spec.type == "BLOCK-LIST") && widget->isWidgetType() &&
            control->widget->isAncestorOf(static_cast<QWidget*>(widget))) {
            return control.get();
        }
    }
    return nullptr;
}

bool FormPane::hasControl(long long cid) const {
    return cid == 0 || find(cid);
}

QWidget* FormPane::widgetNamed(const QString& name) const {
    for (const auto& control : controls_) {
        if (control->spec.name.compare(name, Qt::CaseInsensitive) == 0) {
            return control->widget;
        }
    }
    for (FormPane* page : pages_) {
        if (QWidget* widget = page->widgetNamed(name)) return widget;
    }
    return nullptr;
}

long long FormPane::controlAround(const QWidget* widget) const {
    for (const auto& control : controls_) {
        if (control->widget &&
            (control->widget == widget || control->widget->isAncestorOf(widget))) {
            return control->spec.id;
        }
    }
    return 0;
}

// ---- FormPane: geometry -----------------------------------------------------

Axis::SplitterPosition FormPane::splitterPosition(bool horizontal) const {
    return [this, horizontal](int id) {
        for (Control* splitter : splitters_) {
            if (splitter->spec.id == id) {
                return (horizontal ? splitter->x : splitter->y).lead;
            }
        }
        return 0;                       // as OpenDCL, when there is none
    };
}

void FormPane::keepInside(Control& splitter) {
    bool across = splitter.x.size <= splitter.y.size;
    Axis& axis = across ? splitter.x : splitter.y;
    int extent = across ? width() : height();
    int farthest = extent -
                   static_cast<int>(splitter.spec.integer("ClosestOutside"));
    int nearest = static_cast<int>(splitter.spec.integer("ClosestInside"));
    axis.lead = qMax(nearest, qMin(farthest, axis.lead));
    if (axis.useLead == 0) axis.derive(extent, splitterPosition(across));
}

void FormPane::place() {
    auto placeOne = [this](Control& control) {
        control.x.place(width(), splitterPosition(true));
        control.y.place(height(), splitterPosition(false));
    };
    // The splitters first: others follow them. They can follow each other, in any
    // order, which takes as many rounds as there are of them at most.
    for (size_t round = 0; round < splitters_.size(); ++round) {
        for (Control* splitter : splitters_) {
            placeOne(*splitter);
            keepInside(*splitter);
        }
    }
    for (auto& control : controls_) {
        if (control->spec.type != "SPLITTER") placeOne(*control);
        if (auto* files = dynamic_cast<FileExplorer*>(control->widget)) {
            files->setGeometry(0, 0, qMax(0, width() - files->border.width()),
                               qMax(0, height() - files->border.height()));
            continue;
        }
        control->widget->setGeometry(control->x.lead, control->y.lead,
                                     qMax(0, control->x.size),
                                     qMax(0, control->y.size));
    }
}

void FormPane::resizeEvent(QResizeEvent* event) {
    QWidget::resizeEvent(event);
    place();
    // Dragging a corner resizes many times: say it once in a while.
    if (!reportPending_) {
        reportPending_ = true;
        QTimer::singleShot(0, this, [this]() {
            reportPending_ = false;
            if (isVisible()) reportGeometry();
        });
    }
}

void FormPane::reportGeometry(bool byUser) {
    auto report = [this](OpenDclObject& object, long long cid,
                         const QString& name, int value) {
        if (object.has(name) && object.integer(name) != value) {
            Sexp form = Sexp::makeInt(value);
            object.set(name, form);
            reporter_.changed(fid_, cid, name, form);
            return true;
        }
        return false;
    };
    bool wide = report(spec_.itself, 0, "Width", width());
    bool high = report(spec_.itself, 0, "Height", height());
    std::vector<Control*> splitters;    // that have moved
    for (auto& control : controls_) {
        for (const GeometryName& entry : geometryNames) {
            const Axis& axis = entry.horizontal ? control->x : control->y;
            bool moved = report(control->spec, control->spec.id, entry.name,
                                axis.*entry.value);
            if (moved && entry.value == &Axis::lead &&
                control->spec.type == "SPLITTER") {
                splitters.push_back(control.get());
            }
        }
    }
    for (Control* splitter : splitters) {
        userEvent(*splitter, "SplitterMoved",
                  {Sexp::makeInt(splitter->x.lead),
                   Sexp::makeInt(splitter->y.lead),
                   Sexp::makeInt(splitter->x.size),
                   Sexp::makeInt(splitter->y.size)});
    }
    // OpenDCL does not say it to the program that does it.
    if (byUser && (wide || high)) {
        QString name = spec_.itself.eventName("Size");
        if (!name.isEmpty()) {
            reporter_.event(fid_, 0, name, {Sexp::makeInt(width()),
                                            Sexp::makeInt(height())});
        }
    }
}

void FormPane::setGeometryProperty(Control& control, const QString& name,
                                   int value) {
    const GeometryName* entry = geometryName(name);
    Axis& axis = entry->horizontal ? control.x : control.y;
    int extent = entry->horizontal ? width() : height();
    auto splitter = splitterPosition(entry->horizontal);
    if (entry->value == &Axis::lead) {
        axis.setLead(value, extent, splitter);
    } else if (entry->value == &Axis::size) {
        axis.setSize(value, extent, splitter);
    } else if (entry->value == &Axis::leadDistance) {
        axis.setLeadDistance(value, extent, splitter);
    } else if (entry->value == &Axis::trailDistance) {
        axis.setTrailDistance(value, extent, splitter);
    } else {
        axis.*entry->value = value;     // the distances have another meaning now
    }
    place();
    if (isVisible()) reportGeometry();
}

// ---- FormPane: the program and the user -------------------------------------

bool FormPane::setProperty(long long cid, const QString& name,
                           const Sexp& value) {
    if (cid == 0) {
        spec_.itself.set(name, value);
        return true;                    // the window does the rest
    }
    Control* control = find(cid);
    if (!control) return false;
    if (name.compare("ImageList", Qt::CaseInsensitive) == 0) {
        bool wasQuiet = std::exchange(quiet_, true);
        applyImages(*control, value);
        quiet_ = wasQuiet;
        return true;
    }
    control->spec.set(name, value);
    if (geometryName(name)) {
        setGeometryProperty(*control, name,
                            static_cast<int>(control->spec.integer(name)));
    } else {
        apply(*control, name);
    }
    QString key = name.toLower();
    if (key == "picture" || key == "autosize" || key == "borderstyle") {
        QSize size = automaticSize(*control);
        if (size.isValid()) {
            setGeometryProperty(*control, "Width", size.width());
            setGeometryProperty(*control, "Height", size.height());
        }
    }
    return true;
}

void FormPane::userChanged(Control& control, const QString& property,
                           const Sexp& value) {
    control.spec.set(property, value);
    reporter_.changed(fid_, control.spec.id, property, value);
}

void FormPane::userEvent(Control& control, const QString& event,
                         SexpList arguments) {
    QString name = control.spec.eventName(event);
    if (!name.isEmpty()) {
        reporter_.event(fid_, control.spec.id, name, std::move(arguments));
    }
}

void FormPane::askFirst(Control& control, const QString& event,
                        SexpList arguments,
                        std::function<void(const Sexp&)> then) {
    QString name = control.spec.eventName(event);
    if (name.isEmpty()) then(Sexp::makeNil());
    else reporter_.ask(fid_, control.spec.id, name, std::move(arguments),
                       std::move(then));
}

// Checking an option button unchecks the others of its group. A group begins at
// a button whose BeginGroup is true and goes up to the next one.
void FormPane::optionClicked(Control& clicked) {
    static_cast<QRadioButton*>(clicked.widget)->setChecked(true);
    std::vector<Control*> group;
    bool found = false;
    for (auto& control : controls_) {
        if (control->spec.type != "OPTION-BUTTON") continue;
        if (control->spec.flag("BeginGroup")) {
            if (found) break;
            group.clear();
        }
        group.push_back(control.get());
        if (control.get() == &clicked) found = true;
    }
    Sexp zero = Sexp::makeInt(0), one = Sexp::makeInt(1);
    for (Control* control : group) {
        auto* button = static_cast<QRadioButton*>(control->widget);
        if (control != &clicked && button->isChecked()) {
            button->setChecked(false);
            userChanged(*control, "Value", zero);
        }
    }
    if (clicked.spec.integer("Value") != 1) userChanged(clicked, "Value", one);
    userEvent(clicked, "Clicked", {one});
}

bool FormPane::eventFilter(QObject* object, QEvent* event) {
    Control* control = controlOf(object);
    if (!control && event->type() == QEvent::MouseMove) {
        // over a page, the lines of a list box or of a text box of several
        control = controlOf(object->parent());
        if (control && (control->spec.type == "LIST-BOX" ||
                        control->spec.type == "DWG-LIST" ||
                        control->spec.type == "HTML" ||
                        control->spec.type == "TEXT-BOX")) {
            mouseMoved(*control, *static_cast<QMouseEvent*>(event));
            return false;
        }
        control = nullptr;
    }
    if (!control) return QWidget::eventFilter(object, event);
    if (control->spec.type == "LIST-VIEW" ||
        control->spec.type == "BLOCK-LIST") {
        if (event == passing_) return false;
        if (listViewEvent(*control, object, event)) return true;
        // the rest of this is for what has the focus
        if (qobject_cast<QAbstractItemView*>(object) == nullptr) return false;
    }
    if (control->spec.type == "GRID" || control->spec.type == "TREE") {
        return false;                   // they tell by themselves
    }
    if (event->type() == QEvent::MouseMove) {
        if (auto* view = dynamic_cast<BlockView*>(control->widget)) {
            view->move(static_cast<QMouseEvent*>(event)->position());
        }
        mouseMoved(*control, *static_cast<QMouseEvent*>(event));
        return false;
    }
    if (control->spec.type == "PICTURE-BOX" && control->widget->isEnabled() &&
        pictureBoxEvent(*control, event)) {
        return true;
    }
    if (isCadView(control->spec.type) && control->widget->isEnabled() &&
        cadViewEvent(*control, event)) {
        return true;
    }
    switch (event->type()) {
        case QEvent::FocusIn:
        case QEvent::FocusOut:
            // the list of a combo box takes the focus, and gives it back
            if (static_cast<QFocusEvent*>(event)->reason() !=
                Qt::PopupFocusReason) {
                userEvent(*control, event->type() == QEvent::FocusIn
                                        ? "SetFocus" : "KillFocus");
            }
            break;
        case QEvent::MouseButtonRelease:
            if (isLabelLike(control->spec.type) &&
                static_cast<QMouseEvent*>(event)->button() == Qt::LeftButton) {
                userEvent(*control, "Clicked");
            }
            break;
        case QEvent::KeyRelease:
            if (control->spec.type == "TEXT-BOX") {
                keyHandled(*control, *static_cast<QKeyEvent*>(event));
            }
            break;
        case QEvent::KeyPress: {
            int key = static_cast<QKeyEvent*>(event)->key();
            const QString& type = control->spec.type;
            bool enter = key == Qt::Key_Return || key == Qt::Key_Enter;
            if (type == "TEXT-BOX") {
                // the text does not have the character yet
                if (enter) userEvent(*control, "ReturnPressed");
                keyHandled(*control, *static_cast<QKeyEvent*>(event));
            }
            if (!enter) break;
            bool combo = type == "COMBO-BOX" || type == "IMAGE-COMBO-BOX";
            if ((type == "TEXT-BOX" || combo) &&
                control->spec.flag("ReturnAsTab")) {
                focusNextChild();
                return true;
            }
            if (type == "OPTION-LIST" && control->spec.flag("ReturnAsTab")) {
                focusNextChild();
                return true;
            }
            if ((type == "LIST-BOX" || type == "OPTION-LIST" ||
                 type == "DWG-LIST") &&
                !control->spec.eventName("DblClicked").isEmpty()) {
                userEvent(*control, "DblClicked");
                return true;
            }
            if (type == "LIST-BOX" || type == "OPTION-LIST" ||
                type == "DWG-LIST" || combo) {
                // Enter is for the form, whatever Qt would do with it here
                event->ignore();
                return true;
            }
            break;
        }
        default: break;
    }
    return QWidget::eventFilter(object, event);
}

// ---- FormWindow -------------------------------------------------------------

FormWindow::FormWindow(FormPane* pane, FormReporter& reporter)
    : pane_(pane), reporter_(reporter) {
    const OpenDclObject& form = pane->form();
    pane->setParent(this);
    if (form.type == "MODAL" || form.type == "FILE-DIALOG") {
        setWindowModality(Qt::ApplicationModal);
    }
    Qt::WindowFlags flags = windowFlags() & ~Qt::WindowContextHelpButtonHint;
    if (form.type == "PALETTE" || form.type == "CONTROL-BAR") {
        flags = Qt::Tool;
    } else if (form.has("TitleBar") && !form.flag("TitleBar")) {
        flags |= Qt::FramelessWindowHint;
    }
    setWindowFlags(flags);
    applyProperty("TitleBarText");
    applyProperty("TitleBarIcon");
    applyProperty("BackColor");
    applySize();
}

bool FormWindow::isDialog() const {
    const QString& type = pane_->form().type;
    return type == "MODAL" || type == "MODELESS" || type == "FILE-DIALOG";
}

void FormWindow::applySize() {
    const OpenDclObject& form = pane_->form();
    const QSize least = pane_->leastSize();
    int width = qMax(least.width(), static_cast<int>(form.integer("Width", 200)));
    int height = qMax(least.height(), static_cast<int>(form.integer("Height", 100)));
    setMinimumSize(1, 1);
    setMaximumSize(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
    if (!form.flag("AllowResizing")) {
        setFixedSize(width, height);
        return;
    }
    auto limit = [&form](const char* name, int none) {
        long long value = form.integer(name);
        return value > 0 ? static_cast<int>(value) : none;
    };
    setMinimumSize(limit("MinWidth", 1), limit("MinHeight", 1));
    setMaximumSize(limit("MaxWidth", QWIDGETSIZE_MAX),
                   limit("MaxHeight", QWIDGETSIZE_MAX));
    resize(width, height);
}

void FormWindow::applyProperty(const QString& name) {
    const OpenDclObject& form = pane_->form();
    const QString key = name.toLower();
    if (key == "titlebartext") {
        setWindowTitle(form.text("TitleBarText"));
    } else if (key == "titlebaricon") {
        const OpenDclPicture picture =
            pane_->pictures().value(form.integer("TitleBarIcon", -1));
        setWindowIcon(picture.isNull()
                          ? QIcon()
                          : QIcon(QPixmap::fromImage(picture.seeThrough)));
    } else if (key == "backcolor") {
        QPalette palette = QDialog::palette();
        QColor color = form.color("BackColor", QPalette());
        // -24, transparent, and -16 are the ordinary colour of a dialog
        palette.setColor(QPalette::Window,
                         color.isValid() && form.integer("BackColor") != -16
                             ? color : QPalette().color(QPalette::Window));
        setPalette(palette);
    } else if (key == "width" || key == "height" || key == "allowresizing" ||
               key.startsWith("min") || key.startsWith("max")) {
        applySize();
    }
}

void FormWindow::present(const QPoint* at) {
    if (!presented_) {
        presented_ = true;
        if (placed_) {
            // the program has said where
        } else if (at) {
            move(*at);
        } else if (QScreen* where = screen()) {
            move(where->availableGeometry().center() -
                 QPoint(width() / 2, height() / 2));
        }
    }
    show();
    raise();
    activateWindow();
}

void FormWindow::resizeEvent(QResizeEvent* event) {
    QDialog::resizeEvent(event);
    pane_->setGeometry(rect());
}

void FormWindow::moveEvent(QMoveEvent* event) {
    QDialog::moveEvent(event);
    if (isVisible() && event->pos() != event->oldPos()) {
        event_("Move", {Sexp::makeInt(x()), Sexp::makeInt(y())});
    }
}

void FormWindow::event_(const QString& name, SexpList arguments) {
    QString known = pane_->form().eventName(name);
    if (!known.isEmpty()) {
        reporter_.event(pane_->fid(), 0, known, std::move(arguments));
    }
}

void FormWindow::enterEvent(QEnterEvent* event) {
    QDialog::enterEvent(event);
    event_("MouseEntered");
}

void FormWindow::leaveEvent(QEvent* event) {
    QDialog::leaveEvent(event);
    event_("MouseMovedOff");
}

void FormWindow::keyPressEvent(QKeyEvent* event) {
    switch (event->key()) {
        case Qt::Key_Return:
        case Qt::Key_Enter:
            // Enter presses the button that has the focus, if one has it.
            if (auto* button = qobject_cast<QPushButton*>(focusWidget())) {
                button->click();
            } else if (isDialog()) {
                askToClose(1);
            }
            return;
        case Qt::Key_Escape:
            if (isDialog()) askToClose(2);
            return;
        case Qt::Key_F1:
            event_("Help");
            return;
        default:
            QDialog::keyPressEvent(event);
    }
}

void FormWindow::closeEvent(QCloseEvent* event) {
    // The window goes when it is decided, not now.
    event->ignore();
    if (isEnabled()) askToClose(2);
}

void FormWindow::askToClose(int status) {
    if (asking_) return;
    QString name = pane_->form().eventName("CancelClose");
    if (name.isEmpty()) {
        finish(status);
        return;
    }
    asking_ = true;
    QPointer<FormWindow> self(this);
    reporter_.ask(pane_->fid(), 0, name, {Sexp::makeInt(status == 1 ? 0 : 1)},
                  [self, status](const Sexp& stay) {
        if (!self) return;              // the program has closed it meanwhile
        self->asking_ = false;
        if (!isTrue(stay)) self->finish(status);
    });
}

void FormWindow::finish(int status) {
    if (status == 1) pane_->reportFiles();
    if (isDialog()) event_(status == 1 ? "Ok" : "Cancel");
    reporter_.closed(pane_->fid(), status);
}

} // namespace clautolisp
