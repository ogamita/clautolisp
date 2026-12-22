#include "opendcl_choices.hpp"
#include "opendcl_form.hpp"

#include <QHBoxLayout>
#include <QHelpEvent>
#include <QKeyEvent>
#include <QLocale>
#include <QMouseEvent>
#include <QPainter>
#include <QPointer>
#include <QScrollBar>
#include <QSet>
#include <QStyleOption>
#include <QStyledItemDelegate>
#include <QStylePainter>
#include <QToolTip>
#include <QWheelEvent>

#include <stdexcept>

namespace clautolisp {

// ---- Calendar ---------------------------------------------------------------

namespace {
const int weeks = 6, rows = weeks + 3;  // the title, the names of the days, today
// Windows lets no more be selected, unless it is told; OpenDCL does not tell it.
const int mostDays = 7;
const QDate firstDate(1752, 9, 14), lastDate(9999, 12, 31);
}

Calendar::Calendar(QWidget* parent) : QWidget(parent) {
    start_ = end_ = anchor_ = QDate::currentDate();
    showMonth(start_);
}

void Calendar::showMonth(QDate day) {
    month_ = QDate(day.year(), day.month(), 1);
    update();
}

bool Calendar::allowed(QDate day) const {
    return day.isValid() && day >= (low_.isValid() ? low_ : firstDate) &&
           day <= (high_.isValid() ? high_ : lastDate);
}

bool Calendar::select(QDate start, QDate end) {
    if (end < start) std::swap(start, end);
    if (!allowed(start) || !allowed(end) ||
        start.daysTo(end) >= (several_ ? mostDays : 1)) {
        return false;
    }
    start_ = anchor_ = start;
    end_ = end;
    showMonth(end);
    return true;
}

void Calendar::setSeveral(bool several) {
    several_ = several;
    if (!several) start_ = anchor_ = end_;
    update();
}

void Calendar::setRange(QDate low, QDate high) {
    if (low.isValid() && high.isValid() && high < low) std::swap(low, high);
    low_ = low;
    high_ = high;
    auto inside = [this](QDate day) {
        if (low_.isValid() && day < low_) return low_;
        if (high_.isValid() && day > high_) return high_;
        return day;
    };
    start_ = inside(start_);
    end_ = inside(end_);
    anchor_ = inside(anchor_);
    showMonth(end_);
}

QDate Calendar::firstVisible() const {
    int before = (month_.dayOfWeek() - QLocale().firstDayOfWeek() + 7) % 7;
    return month_.addDays(before ? -before : -7);
}

QDate Calendar::lastVisible() const {
    return firstVisible().addDays(7 * weeks - 1);
}

QRect Calendar::cell(int row, int column) const {
    int left = width() * column / 7, top = height() * row / rows;
    return QRect(left, top, width() * (column + 1) / 7 - left,
                 height() * (row + 1) / rows - top);
}

QRect Calendar::arrow(bool next) const { return cell(0, next ? 6 : 0); }

QRect Calendar::todayRect() const {
    return cell(rows - 1, 0).united(cell(rows - 1, 6));
}

QRect Calendar::dayRect(QDate day) const {
    int index = static_cast<int>(firstVisible().daysTo(day));
    if (!day.isValid() || index < 0 || index >= 7 * weeks) return QRect();
    return cell(2 + index / 7, index % 7);
}

QDate Calendar::dayAt(QPoint at) const {
    for (QDate day = firstVisible(); day <= lastVisible(); day = day.addDays(1)) {
        if (dayRect(day).contains(at)) return day;
    }
    return QDate();
}

void Calendar::go(QDate day, bool extend) {
    if (!allowed(day)) return;
    if (extend && several_) {
        const qint64 most = mostDays - 1;
        day = anchor_.addDays(qBound(-most, anchor_.daysTo(day), most));
    } else {
        anchor_ = day;
    }
    QDate start = qMin(anchor_, day), end = qMax(anchor_, day);
    if (start == start_ && end == end_) return;
    start_ = start;
    end_ = end;
    // while the mouse is held, the days stay where they are
    if (dragging_) update();
    else showMonth(day);
    changed_();
}

void Calendar::paintEvent(QPaintEvent*) {
    QPainter painter(this);
    QLocale locale;
    painter.fillRect(rect(), palette().base());
    QRect title = cell(0, 0).united(cell(0, 6));
    painter.fillRect(title, palette().button());
    painter.setPen(palette().color(QPalette::ButtonText));
    painter.drawText(title, Qt::AlignCenter,
                     locale.standaloneMonthName(month_.month()) + " " +
                         QString::number(month_.year()));
    for (bool next : {false, true}) {
        QStyleOption option;
        option.initFrom(this);
        option.rect = QStyle::alignedRect(Qt::LeftToRight, Qt::AlignCenter,
                                          QSize(8, 8), arrow(next));
        style()->drawPrimitive(next ? QStyle::PE_IndicatorArrowRight
                                    : QStyle::PE_IndicatorArrowLeft,
                               &option, &painter, this);
    }
    painter.setPen(palette().color(QPalette::Text));
    QDate today = QDate::currentDate();
    for (int i = 0; i < 7; ++i) {
        painter.drawText(cell(1, i), Qt::AlignCenter,
                         locale.dayName(firstVisible().addDays(i).dayOfWeek(),
                                        QLocale::ShortFormat));
    }
    painter.drawLine(0, cell(2, 0).top(), width(), cell(2, 0).top());
    for (QDate day = firstVisible(); day <= lastVisible(); day = day.addDays(1)) {
        QRect place = dayRect(day).adjusted(1, 1, -1, -1);
        bool chosen = day >= start_ && day <= end_;
        if (chosen) painter.fillRect(place, palette().highlight());
        bool other = day.month() != month_.month() || !allowed(day);
        painter.setPen(chosen ? palette().color(QPalette::HighlightedText)
                       : other ? palette().color(QPalette::Disabled, QPalette::Text)
                               : palette().color(QPalette::Text));
        painter.drawText(place, Qt::AlignCenter, QString::number(day.day()));
        if (day == today) {
            painter.setPen(palette().color(QPalette::Highlight));
            painter.drawRect(place.adjusted(0, 0, -1, -1));
        }
        if (hasFocus() && day == end_) {
            QStyleOptionFocusRect option;
            option.initFrom(this);
            option.rect = place;
            style()->drawPrimitive(QStyle::PE_FrameFocusRect, &option, &painter,
                                   this);
        }
    }
    painter.setPen(palette().color(QPalette::Text));
    painter.drawText(todayRect(), Qt::AlignCenter,
                     tr("Today: %1").arg(
                         locale.toString(today, QLocale::ShortFormat)));
}

void Calendar::mousePressEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton) return;
    QPoint at = event->position().toPoint();
    for (bool next : {false, true}) {
        // the month changes, and what is selected with it
        if (arrow(next).contains(at)) {
            QDate day = end_.addMonths(next ? 1 : -1);
            if (low_.isValid() && day < low_) day = low_;
            if (high_.isValid() && day > high_) day = high_;
            go(day, false);
            return;
        }
    }
    QDate day = dayAt(at);
    if (todayRect().contains(at)) day = QDate::currentDate();
    else dragging_ = allowed(day);
    if (!allowed(day)) return;
    go(day, event->modifiers() & Qt::ShiftModifier);
    if (!dragging_) selected_();
}

void Calendar::mouseMoveEvent(QMouseEvent* event) {
    QDate day = dayAt(event->position().toPoint());
    if (dragging_ && day.isValid()) go(day, true);
}

void Calendar::mouseReleaseEvent(QMouseEvent* event) {
    if (event->button() != Qt::LeftButton || !dragging_) return;
    dragging_ = false;
    showMonth(end_);
    selected_();
}

void Calendar::keyPressEvent(QKeyEvent* event) {
    // the end that moves
    QDate day = anchor_ == end_ ? start_ : end_;
    switch (event->key()) {
        case Qt::Key_Left: day = day.addDays(-1); break;
        case Qt::Key_Right: day = day.addDays(1); break;
        case Qt::Key_Up: day = day.addDays(-7); break;
        case Qt::Key_Down: day = day.addDays(7); break;
        case Qt::Key_PageUp: day = day.addMonths(-1); break;
        case Qt::Key_PageDown: day = day.addMonths(1); break;
        case Qt::Key_Home: day = QDate(day.year(), day.month(), 1); break;
        case Qt::Key_End:
            day = QDate(day.year(), day.month(), day.daysInMonth());
            break;
        default: event->ignore(); return;
    }
    go(day, event->modifiers() & Qt::ShiftModifier);
}

void Calendar::focusInEvent(QFocusEvent*) { update(); }
void Calendar::focusOutEvent(QFocusEvent*) { update(); }

// ---- OptionList -------------------------------------------------------------

namespace {

class OptionDelegate : public QStyledItemDelegate {
public:
    explicit OptionDelegate(OptionList* list)
        : QStyledItemDelegate(list), list_(list) {}

    void paint(QPainter* painter, const QStyleOptionViewItem& item,
               const QModelIndex& index) const override {
        QStyle* style = list_->style();
        bool enabled = list_->isEnabled() && (index.flags() & Qt::ItemIsEnabled);
        bool chosen = index.row() == list_->current();
        QStyleOptionButton option;
        option.initFrom(list_);
        option.palette = QPalette();    // not the colours of the captions
        option.rect = QRect(item.rect.topLeft() + QPoint(2, 2), QSize(13, 13));
        option.state = chosen ? QStyle::State_On : QStyle::State_Off;
        if (enabled) option.state |= QStyle::State_Enabled;
        painter->save();
        painter->setClipRect(item.rect);
        style->drawPrimitive(QStyle::PE_IndicatorRadioButton, &option, painter,
                             list_);
        QRect place = item.rect.adjusted(20, 2, 0, 0);
        QString text = index.data().toString();
        const int flags = Qt::AlignLeft | Qt::AlignTop | Qt::TextWordWrap;
        painter->setFont(list_->font());
        painter->setPen(list_->palette().color(
            enabled ? QPalette::Active : QPalette::Disabled, QPalette::Text));
        QRect used;
        painter->drawText(place, flags, text, &used);
        if (chosen && list_->hasFocus()) {
            QStyleOptionFocusRect focus;
            focus.initFrom(list_);
            focus.rect = used.adjusted(-2, -2, 2, 2) & item.rect;
            style->drawPrimitive(QStyle::PE_FrameFocusRect, &focus, painter,
                                 list_);
        }
        painter->restore();
    }

private:
    OptionList* list_;
};

} // namespace

OptionList::OptionList(QWidget* parent) : QListWidget(parent) {
    setItemDelegate(new OptionDelegate(this));
    setSelectionMode(NoSelection);
    setEditTriggers(NoEditTriggers);
    setVerticalScrollMode(ScrollPerItem);
    setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    setFrameStyle(QFrame::NoFrame);
}

void OptionList::setCaptions(const QStringList& captions) {
    int top = topIndex();
    clear();
    for (const QString& caption : captions) {
        auto* item = new QListWidgetItem(caption, this);
        item->setSizeHint(QSize(0, rowHeight_));
    }
    if (current_ >= count()) current_ = count() - 1;
    setTopIndex(top);
}

void OptionList::setTips(const QStringList& tips) {
    for (int i = 0; i < count(); ++i) item(i)->setToolTip(tips.value(i));
}

void OptionList::setRowHeight(int height) {
    rowHeight_ = height > 0 ? height : 20;
    for (int i = 0; i < count(); ++i) {
        item(i)->setSizeHint(QSize(0, rowHeight_));
    }
}

void OptionList::setCurrent(int index) {
    current_ = index >= 0 && index < count() ? index : -1;
    if (current_ >= 0) scrollToItem(item(current_));
    viewport()->update();
}

bool OptionList::enabled(int index) const {
    return item(index)->flags() & Qt::ItemIsEnabled;
}

bool OptionList::setButtonEnabled(int index, bool enabled) {
    if (index < 0 || index >= count()) return false;
    Qt::ItemFlags flags = item(index)->flags();
    flags.setFlag(Qt::ItemIsEnabled, enabled);
    item(index)->setFlags(flags);
    return true;
}

int OptionList::topIndex() const {
    if (!isVisible() && top_ >= 0) return top_;
    QModelIndex top = indexAt(QPoint(1, 1));
    return top.isValid() ? top.row() : 0;
}

bool OptionList::setTopIndex(int index) {
    if (index < 0 || index >= count()) return false;
    if (!isVisible()) top_ = index;
    scrollToItem(item(index), PositionAtTop);
    return true;
}

void OptionList::showEvent(QShowEvent* event) {
    QListWidget::showEvent(event);
    if (top_ >= 0 && top_ < count()) scrollToItem(item(top_), PositionAtTop);
    top_ = -1;
}

void OptionList::mousePressEvent(QMouseEvent* event) {
    QListWidgetItem* item = itemAt(event->position().toPoint());
    if (event->button() != Qt::LeftButton || !item || !enabled(row(item))) return;
    setCurrent(row(item));
    chosen_(current_);
}

void OptionList::mouseMoveEvent(QMouseEvent* event) { mouse_(*event); }
void OptionList::mouseReleaseEvent(QMouseEvent*) {}

void OptionList::mouseDoubleClickEvent(QMouseEvent* event) {
    QListWidgetItem* item = itemAt(event->position().toPoint());
    if (event->button() == Qt::LeftButton && item && enabled(row(item))) twice_();
}

// To the next one that is enabled, from the end to the beginning too.
void OptionList::step(int by) {
    int from = current_ >= 0 ? current_ : by > 0 ? -1 : count();
    for (int i = 1; i <= count(); ++i) {
        int index = ((from + by * i) % count() + count()) % count();
        if (index == current_) return;
        if (enabled(index)) {
            setCurrent(index);
            chosen_(index);
            return;
        }
    }
}

void OptionList::keyPressEvent(QKeyEvent* event) {
    switch (event->key()) {
        case Qt::Key_Left: case Qt::Key_Up: step(-1); return;
        case Qt::Key_Right: case Qt::Key_Down: step(1); return;
        default: event->ignore();
    }
}

void OptionList::focusInEvent(QFocusEvent*) { viewport()->update(); }
void OptionList::focusOutEvent(QFocusEvent*) { viewport()->update(); }

// ---- TabStrip ---------------------------------------------------------------

namespace {

// The tabs change by a click only: in Windows these ones never have the focus.
class TabBar : public QTabBar {
public:
    explicit TabBar(TabStrip* strip) : QTabBar(strip), strip_(strip) {
        setFocusPolicy(Qt::NoFocus);
    }
    int minimum_ = -1;
    bool fixed_ = false;
    bool rows_ = false;                 // several rows, when one is too narrow
    bool buttons_ = false;              // drawn as buttons

    // Where the tab is. Qt has one row only: with several ones they are placed,
    // drawn and clicked here.
    QRect place(int index) const {
        return rows_ ? places().value(index) : tabRect(index);
    }
    int at(const QPoint& point) const {
        for (int i = 0; i < count(); ++i) {
            if (isTabVisible(i) && place(i).contains(point)) return i;
        }
        return -1;
    }
    int rowCount() const {
        QSet<int> tops;
        if (rows_) {
            const QList<QRect> all = places();
            for (const QRect& tab : all) if (!tab.isNull()) tops.insert(tab.top());
        }
        return qMax(1, static_cast<int>(tops.size()));
    }
    QSize sizeHint() const override {
        if (!rows_) return QTabBar::sizeHint();
        QSize size(0, 0);
        const QList<QRect> all = places();
        for (const QRect& tab : all) {
            if (!tab.isNull()) {
                size = size.expandedTo(QSize(tab.right() + 1, tab.bottom() + 1));
            }
        }
        return size;
    }
    QSize minimumSizeHint() const override {
        return rows_ ? sizeHint() : QTabBar::minimumSizeHint();
    }

    void updateSizes() {
        // what Qt does when a text changes
        for (int i = 0; i < count(); ++i) setTabText(i, tabText(i));
        QResizeEvent same(size(), size());
        resizeEvent(&same);
        updateGeometry();
    }

protected:
    QSize tabSizeHint(int index) const override {
        QSize size = QTabBar::tabSizeHint(index);
        if (fixed_ && minimum_ <= 0) {
            for (int i = 0; i < count(); ++i) {
                size.setWidth(qMax(size.width(),
                                   QTabBar::tabSizeHint(i).width()));
            }
        } else if (fixed_) {
            size.setWidth(minimum_);
        } else {
            size.setWidth(qMax(size.width(), minimum_));
        }
        return size;
    }
    void mousePressEvent(QMouseEvent* event) override {
        int index = at(event->position().toPoint());
        if (event->button() == Qt::LeftButton && index >= 0) {
            strip_->choose(index);
        }
    }
    bool event(QEvent* event) override {
        if (rows_ && event->type() == QEvent::ToolTip) {
            auto* help = static_cast<QHelpEvent*>(event);
            int index = at(help->pos());
            QToolTip::showText(help->globalPos(),
                               index >= 0 ? tabToolTip(index) : QString(), this);
            return true;
        }
        return QTabBar::event(event);
    }
    void paintEvent(QPaintEvent* event) override {
        if (!rows_ && !buttons_) {
            QTabBar::paintEvent(event);
            return;
        }
        QStylePainter painter(this);
        // the current one last: it can cover its neighbours
        for (int pass = 0; pass < 2; ++pass) {
            for (int i = 0; i < count(); ++i) {
                if (!isTabVisible(i) || (i == currentIndex()) != (pass == 1)) continue;
                if (buttons_) paintButton(painter, i);
                else paintTab(painter, i);
            }
        }
    }
    void mouseReleaseEvent(QMouseEvent*) override {}
    void mouseMoveEvent(QMouseEvent*) override {}
    void wheelEvent(QWheelEvent* event) override { event->ignore(); }

private:
    TabStrip* strip_;

    void paintTab(QStylePainter& painter, int index) {
        QStyleOptionTab option;
        initStyleOption(&option, index);
        option.rect = place(index);
        option.text = tabText(index);
        painter.drawControl(QStyle::CE_TabBarTab, option);
    }
    void paintButton(QStylePainter& painter, int index) {
        QStyleOptionButton option;
        option.initFrom(this);
        option.state &= ~(QStyle::State_HasFocus | QStyle::State_MouseOver);
        option.state |= index == currentIndex()
                            ? QStyle::State_Sunken | QStyle::State_On
                            : QStyle::State_Raised;
        if (!isTabEnabled(index)) option.state &= ~QStyle::State_Enabled;
        option.rect = place(index).adjusted(0, 0, -2, -2);
        option.text = tabText(index);
        option.icon = tabIcon(index);
        option.iconSize = iconSize();
        painter.drawControl(QStyle::CE_PushButton, option);
    }

    // As Windows does: a row takes what fits in it; without a fixed width the tabs
    // are widened to fill their row; and that of the current tab goes next to the
    // page, unless they are buttons.
    QList<QRect> places() const {
        int width = qMax(1, strip_->width());
        QList<QRect> result(count());
        QList<QList<int>> rows;
        int used = 0, height = 0;
        for (int i = 0; i < count(); ++i) {
            if (!isTabVisible(i)) continue;
            QSize size = tabSizeHint(i);
            height = qMax(height, size.height());
            if (rows.isEmpty() || used + size.width() > width) {
                rows.append(QList<int>());
                used = 0;
            }
            rows.last().append(i);
            used += size.width();
        }
        for (int row = 0; !buttons_ && row < rows.size(); ++row) {
            if (rows[row].contains(currentIndex())) {
                rows.append(rows.takeAt(row));
                break;
            }
        }
        for (int row = 0; row < rows.size(); ++row) {
            int left = 0, natural = 0, done = 0;
            for (int i : rows[row]) natural += tabSizeHint(i).width();
            int spare = fixed_ || rows.size() < 2 ? 0 : qMax(0, width - natural);
            for (int i : rows[row]) {
                ++done;
                int more = static_cast<int>(spare * done / rows[row].size() -
                                            spare * (done - 1) / rows[row].size());
                int wide = qMin(width, tabSizeHint(i).width() + more);
                result[i] = QRect(left, row * height, wide, height);
                left += wide;
            }
        }
        return result;
    }
};

} // namespace

TabStrip::TabStrip(QWidget* parent) : QTabWidget(parent) {
    setTabBar(new TabBar(this));
    setFocusPolicy(Qt::NoFocus);
}

void TabStrip::choose(int index) {
    if (index == currentIndex() || !isTabVisible(index)) return;
    QPointer<TabStrip> self(this);
    leaving_(currentIndex(), [self, index](bool allowed) {
        // it can be gone meanwhile, and so can the tab
        if (self && allowed && self->isTabVisible(index)) {
            self->goTo(index);
        }
    });
}

void TabStrip::setTabSizes(int minimum, bool fixed) {
    auto* bar = static_cast<TabBar*>(tabBar());
    bar->minimum_ = minimum;
    bar->fixed_ = fixed;
    bar->updateSizes();
}

void TabStrip::setTabLook(bool rows, bool buttons) {
    auto* bar = static_cast<TabBar*>(tabBar());
    bar->rows_ = rows;
    bar->buttons_ = buttons;
    bar->setUsesScrollButtons(!rows);
    bar->updateSizes();
    bar->update();
}

int TabStrip::rowCount() const {
    return static_cast<TabBar*>(tabBar())->rowCount();
}

QRect TabStrip::tabPlace(int index) const {
    return static_cast<TabBar*>(tabBar())->place(index);
}

void TabStrip::goTo(int index) {
    QWidget* page = currentWidget();
    QWidget* focus = window()->focusWidget();
    if (index != currentIndex() && page && focus && page->isAncestorOf(focus)) {
        focus->clearFocus();
    }
    if (index >= 0) setCurrentIndex(index);
}

int TabStrip::current() const {
    return isTabVisible(currentIndex()) ? currentIndex() : -1;
}

bool TabStrip::showTab(int index) {
    if (index < 0 || index >= count() || isTabVisible(index)) return false;
    bool none = current() < 0;
    setTabVisible(index, true);
    if (none) goTo(index);
    return none;
}

bool TabStrip::hideTab(int index) {
    if (index < 0 || index >= count() || !isTabVisible(index)) return false;
    bool wasCurrent = index == currentIndex();
    if (wasCurrent) {
        // the one after it takes its place, or else the one before
        int other = index + 1;
        while (other < count() && !isTabVisible(other)) ++other;
        if (other >= count()) {
            other = index - 1;
            while (other >= 0 && !isTabVisible(other)) --other;
        }
        goTo(other);
    }
    setTabVisible(index, false);
    return wasCurrent;
}

QSize TabStrip::pageSize() const {
    QStyleOptionTabWidgetFrame option;
    initStyleOption(&option);
    return style()->subElementRect(QStyle::SE_TabWidgetTabContents, &option, this)
        .size();
}

void TabStrip::keyPressEvent(QKeyEvent* event) { event->ignore(); }

// ---- FormPane ---------------------------------------------------------------

namespace {

Sexp number(long long value) { return Sexp::makeInt(value); }

// (YEAR MONTH DAY), nil for no date
Sexp dateForm(QDate day) {
    if (!day.isValid()) return Sexp::makeNil();
    return Sexp::makeList({number(day.year()), number(day.month()),
                           number(day.day())});
}

QDate toDate(const Sexp& form) {
    const SexpList& parts = form.asList();
    if (parts.size() != 3) throw std::invalid_argument("not a date");
    return QDate(static_cast<int>(parts[0].asInt()),
                 static_cast<int>(parts[1].asInt()),
                 static_cast<int>(parts[2].asInt()));
}

} // namespace

void FormPane::makeCalendar(Control& control) {
    Control* self = &control;
    auto* calendar = new Calendar(this);
    control.widget = calendar;
    calendar->changed_ = [this, self]() { userEvent(*self, "SelChanged"); };
    calendar->selected_ = [this, self]() { userEvent(*self, "Select"); };
}

Sexp FormPane::callCalendar(Control& control, const QString& name,
                            const SexpList& arguments) {
    auto* calendar = static_cast<Calendar*>(control.widget);
    bool several = calendar->several();
    if (name == "gettoday") return dateForm(QDate::currentDate());
    if (name == "getcursel") {
        return several ? Sexp::makeNil() : dateForm(calendar->start());
    }
    if (name == "getselrangestart") {
        return several ? dateForm(calendar->start()) : Sexp::makeNil();
    }
    if (name == "getselrangeend") {
        return several ? dateForm(calendar->end()) : Sexp::makeNil();
    }
    if (name == "getrangestart") return dateForm(calendar->low());
    if (name == "getrangeend") return dateForm(calendar->high());
    if (name == "getmonthrangestart") return dateForm(calendar->firstVisible());
    if (name == "getmonthrangeend") return dateForm(calendar->lastVisible());
    if (name == "setcursel") {
        QDate day = toDate(arguments.at(0));
        return Sexp::makeBool(!several && calendar->select(day, day));
    }
    if (name == "setselrange") {
        return Sexp::makeBool(several && calendar->select(toDate(arguments.at(0)),
                                                          toDate(arguments.at(1))));
    }
    if (name == "setrange") {
        calendar->setRange(toDate(arguments.at(0)), toDate(arguments.at(1)));
        return Sexp::makeBool(true);
    }
    throw std::invalid_argument("no such function");
}

void FormPane::makeOptionList(Control& control) {
    Control* self = &control;
    auto* list = new OptionList(this);
    control.widget = list;
    list->chosen_ = [this, self, list](int index) {
        userChanged(*self, "CurrentSelection", number(index));
        userEvent(*self, "SelChanged",
                  {number(index),
                   Sexp::makeString(list->item(index)->text().toStdString())});
    };
    list->twice_ = [this, self]() { userEvent(*self, "DblClicked"); };
    list->mouse_ = [this, self](const QMouseEvent& event) {
        mouseMoved(*self, event);
    };
    if (!control.spec.eventName("MouseMove").isEmpty()) {
        list->viewport()->setMouseTracking(true);
    }
}

void FormPane::applyOptionList(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* list = static_cast<OptionList*>(control.widget);
    if (key == "buttoncaptionlist") {
        list->setCaptions(spec.texts("ButtonCaptionList"));
        list->setTips(spec.texts("ButtonToolTipList"));
    } else if (key == "buttontooltiplist") {
        list->setTips(spec.texts("ButtonToolTipList"));
    } else if (key == "currentselection") {
        list->setCurrent(static_cast<int>(spec.integer("CurrentSelection", -1)));
    } else if (key == "rowheight") {
        list->setRowHeight(static_cast<int>(spec.integer("RowHeight", -1)));
    } else if (key == "enabled") {
        // as in OpenDCL, those the program has disabled are no longer
        for (int i = 0; i < list->count(); ++i) list->setButtonEnabled(i, true);
    } else if (key == "vscrollbar") {
        list->setVerticalScrollBarPolicy(spec.flag("VScrollBar", true)
                                             ? Qt::ScrollBarAsNeeded
                                             : Qt::ScrollBarAlwaysOff);
    }
}

Sexp FormPane::callOptionList(Control& control, const QString& name,
                              const SexpList& arguments) {
    auto* list = static_cast<OptionList*>(control.widget);
    auto index = [&arguments]() {
        return static_cast<int>(arguments.at(0).asInt());
    };
    if (name == "gettopindex") return number(list->topIndex());
    if (name == "settopindex") return Sexp::makeBool(list->setTopIndex(index()));
    if (name == "setbuttonenabled") {
        return Sexp::makeBool(
            list->setButtonEnabled(index(), isTrue(arguments.at(1))));
    }
    throw std::invalid_argument("no such function");
}

void FormPane::makeTabStrip(Control& control) {
    Control* self = &control;
    auto* tabs = new TabStrip(this);
    control.widget = tabs;
    tabs->leaving_ = [this, self](int current, std::function<void(bool)> then) {
        askFirst(*self, "SelChanging", {number(current)},
                 [then](const Sexp& answer) { then(!isTrue(answer)); });
    };
    connect(tabs, &QTabWidget::currentChanged, this, [this, self](int index) {
        if (quiet_) return;
        focusPage(index);
        userEvent(*self, "Changed", {number(index)});
    });
    if (!tabs_) tabs_ = tabs;
}

// The first control of a page that has just appeared gets the focus.
void FormPane::focusPage(int index) {
    for (FormPane* page : pages_) {
        if (qMax(0, page->spec().tabIndex) != index) continue;
        for (const auto& control : page->controls_) {
            QWidget* widget = control->widget;
            if ((widget->focusPolicy() & Qt::TabFocus) && widget->isEnabled() &&
                !widget->isHidden()) {
                widget->setFocus(Qt::TabFocusReason);
                return;
            }
        }
    }
}

void FormPane::applyTabs(Control& control, const QString& key) {
    const OpenDclObject& spec = control.spec;
    auto* tabs = static_cast<TabStrip*>(control.widget);
    if (key == "tabcaptionlist") {
        QStringList captions = spec.texts("TabCaptionList");
        for (int i = 0; i < captions.size(); ++i) {
            if (i >= tabs->count()) addTab(tabs, QString());
            tabs->setTabText(i, captions[i]);
        }
    } else if (key == "mintabwidth" || key == "tabfixedwidth") {
        tabs->setTabSizes(static_cast<int>(spec.integer("MinTabWidth", -1)),
                          spec.flag("TabFixedWidth"));
        return;
    } else if (key == "multirow" || key == "tabstyle") {
        tabs->setTabLook(spec.flag("MultiRow"), spec.integer("TabStyle") == 1);
        return;
    }
    if (key != "tabcaptionlist" && key != "tabimagelist" &&
        key != "tabtooltiplist") {
        return;
    }
    QStringList tips = spec.texts("TabToolTipList");
    SexpList images = spec.properties.value("tabimagelist").value.asList();
    for (int i = 0; i < tabs->count(); ++i) {
        tabs->setTabToolTip(i, tips.value(i));
        long long image = i < static_cast<int>(images.size())
                              ? images[static_cast<size_t>(i)].asInt() : -1;
        QImage picture = image >= 0 && image < spec.images.size()
                             ? spec.images[static_cast<int>(image)] : QImage();
        tabs->setTabIcon(i, picture.isNull()
                                ? QIcon() : QIcon(QPixmap::fromImage(picture)));
        if (!picture.isNull()) tabs->setIconSize(picture.size());
    }
}

void FormPane::addTab(QTabWidget* tabs, const QString& caption) {
    auto* page = new QWidget;
    auto* layout = new QHBoxLayout(page);
    layout->setContentsMargins(0, 0, 0, 0);
    tabs->addTab(page, caption);
}

Sexp FormPane::callTabStrip(Control& control, const QString& name,
                            const SexpList& arguments) {
    auto* tabs = static_cast<TabStrip*>(control.widget);
    if (name == "getcursel") return number(tabs->current());
    if (name == "getrowcount") return number(tabs->rowCount());
    if (name == "getcontrolarea") {
        QSize size = tabs->pageSize();
        return Sexp::makeList({number(size.width()), number(size.height())});
    }
    int index = static_cast<int>(
        qBound(-1LL, static_cast<long long>(arguments.at(0).asInt()), 100000LL));
    bool wasQuiet = quiet_;
    quiet_ = true;                      // clautolisp calls the handler of Changed
    Sexp result;
    if (name == "setcursel") {
        bool there = index >= 0 && index < tabs->count();
        if (there) {
            bool other = index != tabs->current();
            tabs->showTab(index);
            tabs->goTo(index);
            if (other && isVisible()) focusPage(index);
        }
        result = Sexp::makeBool(there);
    } else if (name == "showtab" || name == "hidetab") {
        bool changed = name == "showtab" ? tabs->showTab(index)
                                         : tabs->hideTab(index);
        if (changed && isVisible()) focusPage(tabs->current());
        if (changed) result = number(tabs->current());
    } else {
        quiet_ = wasQuiet;
        throw std::invalid_argument("no such function");
    }
    quiet_ = wasQuiet;
    return result;
}

} // namespace clautolisp
