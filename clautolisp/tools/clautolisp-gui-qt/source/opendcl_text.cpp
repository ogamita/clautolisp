// opendcl_text.cpp -- the functions of the text boxes: their lines, what is
// selected, the characters they take.
//
// The program counts as Windows does: the end of a line is two characters. In a
// box of several lines, a line is one on the screen.

#include "opendcl_form.hpp"
#include "opendcl_grid.hpp"
#include "opendcl_images.hpp"
#include "opendcl_table.hpp"
#include "opendcl_tree.hpp"

#include <QApplication>
#include <QKeyEvent>
#include <QLineEdit>
#include <QPlainTextEdit>
#include <QScrollBar>
#include <QStyle>
#include <QAbstractTextDocumentLayout>
#include <QTextBlock>
#include <QTextLayout>
#include <QValidator>

namespace clautolisp {

namespace {

const char* const filterName = "opendclFilter";

// Only the characters of a string, in a box of one line or of several.
class Characters : public QValidator {
public:
    Characters(const QString& allowed, QWidget* box)
        : QValidator(box), allowed_(allowed) {}
    State validate(QString& text, int&) const override {
        for (QChar one : text) {
            if (!allowed_.contains(one)) return Invalid;
        }
        return Acceptable;
    }
    bool eventFilter(QObject*, QEvent* event) override {
        if (event->type() != QEvent::KeyPress) return false;
        QString text = static_cast<QKeyEvent*>(event)->text();
        int at = 0;
        if (text.isEmpty() || text[0] < QChar(' ') || text[0] == QChar(127) ||
            validate(text, at) == Acceptable) {
            return false;
        }
        QApplication::beep();
        return true;
    }
private:
    QString allowed_;
};

QString predefinedFilter(long long style) {
    static const char* const filters[] = {
        "", "DdGgRrNnSsEeWw 0123456789.'\"-", "0123456789-",
        "Ee +0123456789./'\"-",
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
        "!@#$%^&()_-+}{][",
        "ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "", "\r\n"};
    return style >= 0 && style <= 8 ? filters[style] : "";
}

struct Line {
    int start, length;                  // as Qt counts
};

QList<Line> linesOf(QPlainTextEdit* edit) {
    QList<Line> lines;
    QTextDocument* document = edit->document();
    for (QTextBlock block = document->begin(); block.isValid();
         block = block.next()) {
        document->documentLayout()->blockBoundingRect(block);   // lays it out
        const QTextLayout* layout = block.layout();
        if (layout->lineCount() == 0) {
            lines.append({block.position(), block.length() - 1});
        }
        for (int i = 0; i < layout->lineCount(); ++i) {
            QTextLine line = layout->lineAt(i);
            int length = line.textLength();
            // the last one may count the end of the paragraph
            length = qMin(length, block.length() - 1 - line.textStart());
            lines.append({block.position() + line.textStart(), length});
        }
    }
    return lines;
}

// From the characters of Qt to those of Windows, and the reverse.
int toWindows(const QPlainTextEdit* edit, int position) {
    return position + edit->document()->findBlock(position).blockNumber();
}
int fromWindows(const QPlainTextEdit* edit, int position) {
    for (QTextBlock block = edit->document()->begin(); block.isValid();
         block = block.next()) {
        int start = block.position() + block.blockNumber();
        if (position < start + block.length() + 1) {
            return block.position() + qMin(position - start, block.length() - 1);
        }
    }
    return edit->document()->characterCount() - 1;
}

} // namespace

Sexp FormPane::callTextBox(Control& control, const QString& name,
                           const SexpList& arguments) {
    auto* single = qobject_cast<QLineEdit*>(control.widget);
    auto* edit = qobject_cast<QPlainTextEdit*>(control.widget);
    auto number = [&arguments](size_t i) {
        return static_cast<int>(
            qBound(-1000000000LL, arguments.at(i).asInt(), 1000000000LL));
    };
    auto form = [](const QString& text) {
        return Sexp::makeString(text.toStdString());
    };
    if (name == "getfilter") {
        QVariant own = control.widget->property(filterName);
        return form(own.isValid()
                        ? own.toString()
                        : predefinedFilter(control.spec.integer("FilterStyle")));
    }
    if (name == "setfilter") {
        QString allowed = decodeText(arguments.at(0));
        control.widget->setProperty(filterName, allowed);
        // it takes the place of the predefined one
        if (single) delete single->validator();
        else delete edit->findChild<QValidator*>();
        if (!allowed.isEmpty()) {
            auto* characters = new Characters(allowed, control.widget);
            if (single) single->setValidator(characters);
            else control.widget->installEventFilter(characters);
        }
        return Sexp::makeBool(true);
    }
    if (name == "getlinecount") {
        return Sexp::makeInt(single ? 1 : linesOf(edit).size());
    }
    if (name == "getline" || name == "getlinelength") {
        bool text = name == "getline";
        int line = number(0);
        QString whole = single ? single->text() : edit->toPlainText();
        QList<Line> lines = single ? QList<Line>{{0, int(whole.size())}}
                                   : linesOf(edit);
        if (line == -1 && !text) {      // that of the caret
            int caret = single ? 0 : edit->textCursor().position();
            while (line + 1 < lines.size() && lines[line + 1].start <= caret) ++line;
        }
        Line found = line >= 0 && line < lines.size() ? lines[line] : Line{0, 0};
        if (text) return form(whole.mid(found.start, found.length));
        return Sexp::makeInt(found.length);
    }
    if (name == "getfirstvisibleline") {
        // in a box of one line, the first character that is seen
        return Sexp::makeInt(
            edit ? edit->verticalScrollBar()->value()
                 : single->cursorPositionAt(QPoint(0, single->height() / 2)));
    }
    if (name == "linescroll") {
        if (edit) {
            QScrollBar* bar = edit->verticalScrollBar();
            bar->setValue(bar->value() + number(0));
        }
        return Sexp::makeBool(true);
    }
    if (name == "getsel") {
        // the end first, as OpenDCL gives them
        int start, end;
        if (single) {
            start = single->hasSelectedText() ? single->selectionStart()
                                              : single->cursorPosition();
            end = start + static_cast<int>(single->selectedText().size());
        } else {
            start = toWindows(edit, edit->textCursor().selectionStart());
            end = toWindows(edit, edit->textCursor().selectionEnd());
        }
        return Sexp::makeList({Sexp::makeInt(end), Sexp::makeInt(start)});
    }
    if (name == "setsel") {
        int start = number(0), end = number(1);
        int last = single ? static_cast<int>(single->text().size())
                          : toWindows(edit, edit->document()->characterCount() - 1);
        if (end < 0 || end > last) end = last;
        start = qMin(start, last);
        if (single) {
            if (start < 0) single->deselect();
            else if (start == end) single->setCursorPosition(start);
            else single->setSelection(start, end - start);
        } else {
            int down = edit->verticalScrollBar()->value();
            QTextCursor cursor = edit->textCursor();
            if (start < 0) {
                cursor.clearSelection();
            } else {
                cursor.setPosition(fromWindows(edit, start));
                cursor.setPosition(fromWindows(edit, end), QTextCursor::KeepAnchor);
            }
            edit->setTextCursor(cursor);
            if (isTrue(arguments.at(2))) edit->verticalScrollBar()->setValue(down);
            else edit->ensureCursorVisible();
        }
        if (!control.widget->hasFocus()) {
            control.widget->setFocus(Qt::OtherFocusReason);
        }
        return Sexp::makeBool(true);
    }
    if (name == "replacesel") {
        QString text = decodeText(arguments.at(0));
        if (single) {
            // neither the filter nor the limit are for the program
            const QValidator* filter = single->validator();
            single->setValidator(nullptr);
            int length = static_cast<int>(single->text().size() + text.size() -
                                          single->selectedText().size());
            if (length > single->maxLength()) {
                // which forgets what is selected
                int start = single->selectionStart(), caret = single->cursorPosition();
                int selected = static_cast<int>(single->selectedText().size());
                single->setMaxLength(length);
                single->setCursorPosition(caret);
                if (start >= 0) single->setSelection(start, selected);
            }
            single->insert(text);       // says textEdited
            single->setValidator(filter);
        } else {
            edit->insertPlainText(text.replace("\r\n", "\n"));
            edit->document()->setModified(true);
        }
        return Sexp::makeBool(true);
    }
    if (name == "ismodified") {
        return Sexp::makeBool(single ? single->isModified()
                                     : edit->document()->isModified());
    }
    if (name == "settabstops") {
        if (!edit) return Sexp::makeNil();
        edit->setTabStopDistance(qMax(0, number(0)) *
                                 edit->fontMetrics().averageCharWidth());
        return Sexp::makeBool(true);
    }
    if (name == "undo") {
        // Windows says so of a box of one line whatever happens
        if (single) {
            single->undo();
            return Sexp::makeBool(true);
        }
        bool possible = edit->document()->isUndoAvailable();
        edit->undo();
        return Sexp::makeBool(possible);
    }
    throw std::invalid_argument("no such function");
}

void FormPane::applyImages(Control& control, const Sexp& value) {
    QVector<QImage>& images = control.spec.images;
    images = value.type() == Sexp::Type::Nil ? QVector<QImage>()
                                             : decodeImageList(value);
    if (auto* grid = dynamic_cast<Grid*>(control.widget)) {
        grid->setImages(images);
        apply(control, "columns");
        grid->viewport()->update();
    } else if (auto* list = dynamic_cast<ListView*>(control.widget)) {
        list->setImages(images);
    } else if (auto* tree = dynamic_cast<Tree*>(control.widget)) {
        tree->setImages(images);
        tree->viewport()->update();
    } else if (control.spec.type == "TAB-STRIP") {
        apply(control, "tabimagelist");
    }
}

} // namespace clautolisp
