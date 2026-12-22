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

class QKeyEvent;
class QLineEdit;
class QListWidgetItem;
class QMouseEvent;
class QTabWidget;
class QTimer;
class QValidator;

namespace clautolisp {

class Dragging;

class FormReporter {
public:
    virtual ~FormReporter() = default;
    virtual void event(long long fid, long long cid, const QString& name,
                       SexpList arguments) = 0;
    // The same, for an event whose handler returns something.
    virtual void ask(long long fid, long long cid, const QString& name,
                     SexpList arguments,
                     std::function<void(const Sexp&)> then) = 0;
    // Have what the user can choose from in a cell of a grid: ((TEXT VALUE)...).
    virtual void askItems(long long fid, long long cid, int row, int column,
                          std::function<void(const Sexp&)> then) = 0;
    virtual void changed(long long fid, long long cid, const QString& name,
                         const Sexp& value) = 0;
    // The user has closed the form; its window is to be deleted.
    virtual void closed(long long fid, int status) = 0;
};

// Where a control is along one direction of its form, left to right or top to
// bottom. Its leading edge is its left or top one, the trailing edge the other.
// Each also has a distance from what it can follow: LeftFromRight is
// leadDistance, RightFromRight trailDistance.
struct Axis {
    bool downwards = false;             // top to bottom
    int lead = 0;
    int size = 0;
    // From the edge to the end of the form; but from the middle of the form or
    // from the splitter to the edge, when that is what the edge follows. OpenDCL
    // has the distance of a bottom edge above its splitter, whence downwards.
    int leadDistance = 0;
    int trailDistance = 0;
    // What the edges follow: 0 the beginning of the form (for the trailing
    // edge: the size), 1 its end, 2 its middle; otherwise the number of a
    // splitter.
    int useLead = 0;
    int useTrail = 0;

    using SplitterPosition = std::function<int(int id)>;
    // The form or a splitter has changed, or what the edges follow.
    void place(int extent, const SplitterPosition& splitter);
    void setLead(int value, int extent, const SplitterPosition& splitter);
    void setSize(int value, int extent, const SplitterPosition& splitter);
    void setLeadDistance(int value, int extent, const SplitterPosition& splitter);
    void setTrailDistance(int value, int extent, const SplitterPosition& splitter);
    void derive(int extent, const SplitterPosition& splitter);
};

// Limit what the user can type in LINE to the TextLimit of SPEC. TEXT, which the
// program puts there, can be longer.
void limitText(QLineEdit* line, const OpenDclObject& spec, const QString& text);

// What restricts the characters the user types: STYLE is that of the property
// FilterStyle, from 1 to 6, or 9 for an amount and 10 for a percentage.
QValidator* makeFilter(int style, QObject* parent);

// What the handlers of the mouse get: the buttons that are down and the keys
// Shift and Control, as Windows has them; and the number of BUTTON, 0 for another.
Sexp flagsOf(Qt::MouseButtons buttons, Qt::KeyboardModifiers modifiers);
int buttonNumber(Qt::MouseButton button);

struct Control {
    OpenDclObject spec;
    QWidget* widget = nullptr;
    Axis x, y{true};
    bool pressed = false;               // the mouse, on a picture box or a list view
};

class FormPane : public QWidget {
    Q_OBJECT
    friend class Dragging;
public:
    FormPane(long long fid, const OpenDclFormSpec& spec,
             const OpenDclPictures& pictures, FormReporter& reporter,
             QWidget* parent = nullptr);

    // The types of controls that have a widget here.
    static QStringList controlTypes();

    long long fid() const { return fid_; }
    const OpenDclFormSpec& spec() const { return spec_; }
    OpenDclObject& form() { return spec_.itself; }
    const OpenDclPictures& pictures() const { return pictures_; }
    // What shows one of them takes the new one when its property is set again.
    void setPictures(const OpenDclPictures& pictures) { pictures_ = pictures; }

    // Return false when there is no such control or property.
    bool hasControl(long long cid) const;
    // The room a file explorer needs, else nothing much.
    QSize leastSize() const;
    // Tell the program which files the user has chosen, in a file dialog.
    void reportFiles();
    bool setProperty(long long cid, const QString& name, const Sexp& value);
    // What the function "ListBox-GetTopIndex" and the like returns; throws
    // std::invalid_argument when CID has no such function.
    Sexp call(long long cid, const QString& function, const SexpList& arguments);
    // Draw in the picture box CID; throws std::runtime_error.
    void draw(long long cid, const SexpList& drawings);
    void addPage(FormPane* page);
    // Say what has changed in the geometry since the last time.
    void reportGeometry(bool byUser = true);
    // The program gives the form another size.
    void resizeNow(QSize size);

    QWidget* widgetNamed(const QString& name) const;
    // The control WIDGET is, or is a part of; 0 when there is none.
    long long controlAround(const QWidget* widget) const;
    const QVector<FormPane*>& pages() const { return pages_; }

    bool eventFilter(QObject* object, QEvent* event) override;

protected:
    void resizeEvent(QResizeEvent* event) override;

private:
    long long fid_;
    OpenDclFormSpec spec_;
    OpenDclPictures pictures_;
    FormReporter& reporter_;
    std::vector<std::unique_ptr<Control>> controls_;
    std::vector<Control*> order_;       // the first is in front of the others
    QWidget* start_;                    // before the first one for the Tab key
    std::vector<Control*> splitters_;   // those of controls_ that are one
    QVector<FormPane*> pages_;
    QTabWidget* tabs_ = nullptr;
    Dragging* dragging_;
    QTimer* timer_ = nullptr;           // of dcl-Form-StartTimer
    bool quiet_ = true;                 // changes come from the program
    bool reportPending_ = false;
    QEvent* passing_ = nullptr;         // see listViewEvent

    Control* find(long long cid) const;
    void orderTabs();
    void startTimer(int milliseconds);
    // The functions of any form, and of any control.
    Sexp callForm(const QString& name, const SexpList& arguments);
    Sexp callControl(Control& control, const QString& name,
                     const SexpList& arguments);
    Control* controlOf(QObject* widget) const;
    void makeWidget(Control& control);
    void apply(Control& control, const QString& name);
    void applyFont(Control& control);
    void applyColors(Control& control);
    void applyToolTip(Control& control);
    void makeTabStrip(Control& control);
    void applyTabs(Control& control, const QString& key);
    Sexp callTabStrip(Control& control, const QString& name,
                      const SexpList& arguments);
    static void addTab(QTabWidget* tabs, const QString& caption);
    void focusPage(int index);
    Sexp callTextBox(Control& control, const QString& name,
                     const SexpList& arguments);
    // CONTROL has another image list: VALUE, as a project holds it, or nil.
    void applyImages(Control& control, const Sexp& value);
    void makeCalendar(Control& control);
    Sexp callCalendar(Control& control, const QString& name,
                      const SexpList& arguments);
    void makeOptionList(Control& control);
    void applyOptionList(Control& control, const QString& key);
    Sexp callOptionList(Control& control, const QString& name,
                        const SexpList& arguments);
    void makeComboBox(Control& control);
    void makeListBox(Control& control);
    // The drawings in a folder: a list box with their previews.
    void makeDrawingList(Control& control);
    void decorateDrawings(Control& control);
    void drawingListDoubleClicked(Control& control, QListWidgetItem* item);
    void applyList(Control& control, const QString& key);
    void applySelection(Control& control);
    // The user has selected the items INDICES of CONTROL, or has typed TEXT in
    // its edit box.
    void selected(Control& control, const QList<int>& indices);
    void chooseOtherColor(Control& control);
    void typed(Control& control, const QString& text);
    void makeListView(Control& control);
    void rowMarked(Control& control, int row);
    void applyListView(Control& control, const QString& key);
    bool listViewEvent(Control& control, QObject* object, QEvent* event);
    Sexp callListView(Control& control, const QString& name,
                      const SexpList& arguments);
    void makeGrid(Control& control);
    void applyGrid(Control& control, const QString& key);
    Sexp callGrid(Control& control, const QString& name,
                  const SexpList& arguments);
    void makeTree(Control& control);
    void applyTree(Control& control, const QString& key);
    Sexp callTree(Control& control, const QString& name,
                  const SexpList& arguments);
    // Sliders, progress bars and the like, and hyperlinks.
    static bool isValueControl(const QString& type);
    void makeValueControl(Control& control);
    void applyValueControl(Control& control, const QString& key);
    Sexp callValueControl(Control& control, const QString& name,
                          const SexpList& arguments);
    void makePictureControl(Control& control);
    void applyPicture(Control& control, const QString& key);
    QSize automaticSize(const Control& control) const;
    bool pictureBoxEvent(Control& control, QEvent* event);
    // What the handlers of a button of the mouse get: button flags x y.
    static SexpList mouseArguments(const Control& control,
                                   const QMouseEvent& event);
    bool wheelHandled(Control& control, const QWheelEvent& event);
    void mouseMoved(Control& control, const QMouseEvent& event);
    Sexp callPictureBox(Control& control, const QString& name,
                        const SexpList& arguments);
    // Slide views, hatch patterns, previews of drawings and blocks.
    static bool isCadView(const QString& type);
    void makeCadView(Control& control);
    void applyCadView(Control& control, const QString& key);
    void applyBlockView(Control& control, const QString& key);
    bool cadViewEvent(Control& control, QEvent* event);
    // The images of a list of blocks, which is a list view.
    void applyBlockScenes(Control& control);
    Sexp callCadView(Control& control, const QString& name,
                     const SexpList& arguments);
    void makeFileExplorer(Control& control);
    Sexp callFileExplorer(Control& control, const QString& name,
                          const SexpList& arguments);
    void makeHtml(Control& control);
    Sexp callHtml(Control& control, const QString& name,
                  const SexpList& arguments);
    Sexp callAnimation(Control& control, const QString& name,
                       const SexpList& arguments);
    void place();
    // Move SPLITTER where its ClosestInside and ClosestOutside let it be.
    void keepInside(Control& splitter);
    Axis::SplitterPosition splitterPosition(bool horizontal) const;
    void setGeometryProperty(Control& control, const QString& name, int value);
    // The user has done something to CONTROL.
    void userChanged(Control& control, const QString& property,
                     const Sexp& value);
    void userEvent(Control& control, const QString& event,
                   SexpList arguments = {});
    // The same, and return whether the program has a handler for it.
    bool handled(Control& control, const QString& event,
                 SexpList arguments = {});
    // Call THEN once the program has dealt with the event, at once if it has no
    // handler for it.
    void askFirst(Control& control, const QString& event, SexpList arguments,
                  std::function<void(const Sexp&)> then);
    // Say KeyDown or KeyUp, and return the same.
    bool keyHandled(Control& control, const QKeyEvent& what);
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
    void moveTo(QPoint at);
    void resizeTo(int width, int height);
    void center();
    // Return whether it was enabled.
    bool enable(bool enabled);

    void accept() override { askToClose(1); }
    void reject() override { askToClose(2); }

protected:
    void closeEvent(QCloseEvent* event) override;
    void enterEvent(QEnterEvent* event) override;
    void leaveEvent(QEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void moveEvent(QMoveEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;

private:
    FormPane* pane_;
    FormReporter& reporter_;
    bool asking_ = false;
    bool presented_ = false;
    bool placed_ = false;               // the program has moved it
    QPointer<QWidget> focused_;         // before it was disabled

    void applySize();
    bool isDialog() const;              // Enter and Esc close it
    void askToClose(int status);
    void finish(int status);
    void event_(const QString& name, SexpList arguments = {});
};

} // namespace clautolisp
