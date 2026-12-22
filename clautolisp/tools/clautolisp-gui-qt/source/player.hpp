#pragma once
//
// Runs a script instead of a user, to try the renderer without one: a file of
// s-expressions, done one after the other. A form named FORM is one that is
// shown, or that the script waits for; CONTROL is a name too.
//
//   (:click FORM CONTROL)          press and release the mouse button on it
//   (:click FORM CONTROL X Y)      the same at this point of it
//   (:type FORM CONTROL "text")    select what it has and type over it
//   (:key FORM :enter)             or :escape, :tab, :space, :left, :right, :up,
//                                  :down, :page-up, :page-down, :home, :end: press it
//   (:tab FORM CONTROL INDEX)      choose a page of a tab strip
//   (:select FORM CONTROL INDEX)   click on an item of a list box, or choose one of
//                                  a combo box; with a fourth argument, t, press
//                                  Control too
//   (:drop FORM CONTROL)           have the list of a combo box appear
//   (:double-click FORM CONTROL)   on the current item of a list box
//   (:right-click FORM CONTROL)
//   (:drag FORM CONTROL X1 Y1 X2 Y2)  press at a point of it, release at another
//   (:pixels FORM CONTROL X Y ...) with --replay, write the colours of these points
//   (:item FORM CONTROL "text")    click on this item of a tree; with a fourth
//                                  argument, :button, :double or :right, on its
//                                  button, twice, or with the other button
//   (:day FORM CONTROL (YEAR MONTH DAY))  click on a day of a calendar; with a
//                                  fourth argument, t, press Shift too
//   (:enter FORM) (:leave FORM)    the mouse comes over the form, and leaves it
//   (:move FORM CONTROL X Y)       the mouse moves over the control
//   (:choose FORM CONTROL "file")  in the dialog a cell of a grid has opened, or in a
//                                  file explorer: as if it were typed
//   (:file-type FORM CONTROL N)    the type of the files a file explorer shows
//   (:drag-drop FORM CONTROL FROM FORM2 CONTROL2 TO [T])   T: with the Control key.
//                                  FROM and TO are a row, the text of an item of a
//                                  tree, (X Y), or nil for the middle
//   (:drop-on FORM CONTROL TO "text" [T])    from another program; a list of files
//                                  in place of the text
//   (:next FORM)                   wait until this form is shown again, after it was
//                                  closed: otherwise what follows can still be done
//                                  in the window that is about to go
//   (:resize FORM WIDTH HEIGHT)
//   (:close FORM)                  close its window as the window manager does
//   (:answer TITLE "Yes")          press this button of the dialog with this title
//   (:answer TITLE INDEX)          click on an item of its list, or on this colour
//   (:answer TITLE :escape)        or :enter: press this key in it
//   (:answer TITLE "file" t)       type this name in a dialog for files or colours, and
//                                  take it
//   (:grab FORM "file.png")        write a picture of the form
//   (:wait MILLISECONDS)
//   (:quit)
//
// Anything else is a message, dealt with as if the runtime had sent it.

#include "opendcl_server.hpp"

#include <QElapsedTimer>
#include <QList>
#include <QPointer>
#include <QObject>

namespace clautolisp {

class Player : public QObject {
    Q_OBJECT
public:
    // Throws std::runtime_error when FILE cannot be read. When the script is
    // finished the program ends if ALONE, that is if nobody else talks to it.
    Player(const std::string& file, OpenDclServer& server,
           std::function<void(const Sexp&)> message, bool alone,
           QObject* parent = nullptr);

private:
    OpenDclServer& server_;
    std::function<void(const Sexp&)> message_;
    bool alone_;
    SexpList script_;
    size_t next_ = 0;
    QElapsedTimer waiting_;
    QList<QPointer<FormWindow>> met_;   // the forms it has begun with

    void step();
    // Return false to try again later.
    bool perform(const SexpList& action);
};

} // namespace clautolisp
