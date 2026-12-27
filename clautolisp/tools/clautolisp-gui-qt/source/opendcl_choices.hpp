#pragma once
//
// The widgets of the OpenDCL calendars, option lists and tab strips.

#include <QDate>
#include <QListWidget>
#include <QTabBar>
#include <QTabWidget>

#include <functional>

namespace clautolisp {

// A month, of which the user selects a day, or a few days in a row.
class Calendar : public QWidget {
public:
    explicit Calendar(QWidget* parent);
    std::function<void()> changed_;     // the user has selected something else
    std::function<void()> selected_;    // the user has clicked on a day

    void setSeveral(bool several);      // days in a row
    bool several() const { return several_; }
    QDate start() const { return start_; }
    QDate end() const { return end_; }
    // False, and nothing happens, when that cannot be selected.
    bool select(QDate start, QDate end);
    // What the user can select; an invalid date is no limit.
    void setRange(QDate low, QDate high);
    QDate low() const { return low_; }
    QDate high() const { return high_; }
    // The first and the last day that are visible.
    QDate firstVisible() const;
    QDate lastVisible() const;
    QRect dayRect(QDate day) const;     // empty when it is not visible

protected:
    void paintEvent(QPaintEvent* event) override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;

private:
    QDate month_;                       // its first day
    QDate start_, end_, anchor_;
    QDate low_, high_;
    bool several_ = false, dragging_ = false;

    QRect cell(int row, int column) const;
    QRect arrow(bool next) const;
    QRect todayRect() const;
    QDate dayAt(QPoint at) const;       // invalid where there is none
    bool allowed(QDate day) const;
    void showMonth(QDate day);
    // The user goes to DAY; if EXTEND, from the anchor to it.
    void go(QDate day, bool extend);
};

// Buttons, one of which is chosen, in a list that scrolls.
class OptionList : public QListWidget {
public:
    explicit OptionList(QWidget* parent);
    std::function<void(int)> chosen_;   // by the user
    std::function<void()> twice_;       // double click
    std::function<void(const QMouseEvent&)> mouse_;

    void setCaptions(const QStringList& captions);  // all are enabled then
    void setTips(const QStringList& tips);
    void setRowHeight(int height);
    void setCurrent(int index);         // -1 for none
    int current() const { return current_; }
    bool setButtonEnabled(int index, bool enabled);
    int topIndex() const;
    bool setTopIndex(int index);

protected:
    void mousePressEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void mouseDoubleClickEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;
    void showEvent(QShowEvent* event) override;

private:
    int current_ = -1;
    int rowHeight_ = 20;
    int top_ = -1;                      // to scroll to when it is shown
    bool enabled(int index) const;
    void step(int by);
};

class TabStrip : public QTabWidget {
public:
    explicit TabStrip(QWidget* parent);
    // Whether the user may leave the tab that is current: call THEN, once, with
    // the answer.
    std::function<void(int current, std::function<void(bool)> then)> leaving_;

    void choose(int index);             // what a click does
    void setTabSizes(int minimum, bool fixed);
    // Several rows when the tabs do not fit in one; the look of buttons.
    void setTabLook(bool rows, bool buttons);
    int rowCount() const;
    QRect tabPlace(int index) const;    // in the bar
    // Return whether another tab has become current.
    bool showTab(int index);
    bool hideTab(int index);
    int current() const;                // -1 when all are hidden
    QSize pageSize() const;
    // Make INDEX current. No other control gets the focus meanwhile, as it would
    // when the page that has it disappears.
    void goTo(int index);

protected:
    void keyPressEvent(QKeyEvent* event) override;
};

} // namespace clautolisp
