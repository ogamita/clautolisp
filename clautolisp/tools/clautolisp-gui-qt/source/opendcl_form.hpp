#pragma once
//
// OpenDCL forms: a FormPane holds the controls of one form or tab page and
// places them; a FormWindow is the window around the pane of a form.
//
// What the user does is said to a FormReporter, in the terms of
// autolisp-opendcl/documentation/wire-protocol.org.

#include "opendcl_project.hpp"

#include <QDialog>
#include <QPointer>
#include <QWidget>

#include <functional>
#include <memory>
#include <vector>

class QLineEdit;
class QTabWidget;

namespace clautolisp {

class FormReporter {
public:
    virtual ~FormReporter() = default;
    virtual void event(long long fid, long long cid, const QString& name,
                       SexpList arguments) = 0;
    // The same, for an event whose handler returns something.
    virtual void ask(long long fid, long long cid, const QString& name,
                     SexpList arguments,
                     std::function<void(const Sexp&)> then) = 0;
    virtual void changed(long long fid, long long cid, const QString& name,
                         const Sexp& value) = 0;
    // The user has closed the form; its window is to be deleted.
    virtual void closed(long long fid, int status) = 0;
};

// Where a control is along one direction of its form, left to right or top to
// bottom. Its leading edge is its left or top one, the trailing edge the other.
// Each has a distance from the end of the form too: LeftFromRight is
// leadFromEnd, RightFromRight trailFromEnd.
struct Axis {
    int lead = 0;
    int size = 0;
    int leadFromEnd = 0;
    int trailFromEnd = 0;
    // What the edges follow: 0 the beginning of the form (for the trailing
    // edge: the size), 1 its end, 2 its middle, 10 and more a splitter.
    int useLead = 0;
    int useTrail = 0;
    int middle = 0;                     // twice the distance to the middle
    int leadSplitter = 0;               // where the splitter was
    int trailSplitter = 0;

    using SplitterPosition = std::function<int(int id, int fallback)>;
    void start(int extent, const SplitterPosition& splitter);
    void place(int extent, const SplitterPosition& splitter);
    void setLead(int value, int extent);
    void setSize(int value, int extent);
    void setTrailFromEnd(int value, int extent);
private:
    void derive(int extent);
};

// Limit what the user can type in LINE to the TextLimit of SPEC. TEXT, which the
// program puts there, can be longer.
void limitText(QLineEdit* line, const OpenDclObject& spec, const QString& text);

struct Control {
    OpenDclObject spec;
    QWidget* widget = nullptr;
    Axis x, y;
};

class FormPane : public QWidget {
    Q_OBJECT
public:
    FormPane(long long fid, const OpenDclFormSpec& spec, FormReporter& reporter,
             QWidget* parent = nullptr);

    // The types of controls that have a widget here.
    static QStringList controlTypes();

    long long fid() const { return fid_; }
    const OpenDclFormSpec& spec() const { return spec_; }
    OpenDclObject& form() { return spec_.itself; }

    // Return false when there is no such control or property.
    bool hasControl(long long cid) const;
    bool setProperty(long long cid, const QString& name, const Sexp& value);
    // What the function "ListBox-GetTopIndex" and the like returns; throws
    // std::invalid_argument when CID has no such function.
    Sexp call(long long cid, const QString& function, const SexpList& arguments);
    void addPage(FormPane* page);
    // Say what has changed in the geometry since the last time.
    void reportGeometry();

    QWidget* widgetNamed(const QString& name) const;
    const QVector<FormPane*>& pages() const { return pages_; }

    bool eventFilter(QObject* object, QEvent* event) override;

protected:
    void resizeEvent(QResizeEvent* event) override;

private:
    long long fid_;
    OpenDclFormSpec spec_;
    FormReporter& reporter_;
    std::vector<std::unique_ptr<Control>> controls_;
    QVector<FormPane*> pages_;
    QTabWidget* tabs_ = nullptr;
    bool quiet_ = true;                 // changes come from the program
    bool reportPending_ = false;

    Control* find(long long cid) const;
    Control* controlOf(QObject* widget) const;
    void makeWidget(Control& control);
    void apply(Control& control, const QString& name);
    void applyFont(Control& control);
    void applyColors(Control& control);
    void applyToolTip(Control& control);
    void applyTabs(Control& control);
    void makeComboBox(Control& control);
    void makeListBox(Control& control);
    void applyList(Control& control, const QString& key);
    void applySelection(Control& control);
    // The user has selected the items INDICES of CONTROL, or has typed TEXT in
    // its edit box.
    void selected(Control& control, const QList<int>& indices);
    void typed(Control& control, const QString& text);
    void place();
    Axis::SplitterPosition splitterPosition(bool horizontal) const;
    void setGeometryProperty(Control& control, const QString& name, int value);
    // The user has done something to CONTROL.
    void userChanged(Control& control, const QString& property,
                     const Sexp& value);
    void userEvent(Control& control, const QString& event,
                   SexpList arguments = {});
    void optionClicked(Control& control);
};

class FormWindow : public QDialog {
    Q_OBJECT
public:
    FormWindow(FormPane* pane, FormReporter& reporter);

    FormPane* pane() const { return pane_; }
    void applyProperty(const QString& name);
    // Show the window, at AT or in the middle of the screen the first time.
    void present(const QPoint* at);

    void accept() override { askToClose(1); }
    void reject() override { askToClose(2); }

protected:
    void closeEvent(QCloseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void moveEvent(QMoveEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;

private:
    FormPane* pane_;
    FormReporter& reporter_;
    bool asking_ = false;
    bool presented_ = false;

    void applySize();
    bool isDialog() const;              // Enter and Esc close it
    void askToClose(int status);
    void finish(int status);
    void event_(const QString& name, SexpList arguments = {});
};

} // namespace clautolisp
