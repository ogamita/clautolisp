// opendcl_dialogs.cpp -- see opendcl_dialogs.hpp.

#include "opendcl_dialogs.hpp"
#include "opendcl_files.hpp"
#include "opendcl_project.hpp"

#include <QApplication>
#include <QCloseEvent>
#include <QCursor>
#include <QDesktopServices>
#include <QDialogButtonBox>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QHeaderView>
#include <QKeyEvent>
#include <QMessageBox>
#include <QPushButton>
#include <QScreen>
#include <QStorageInfo>
#include <QTreeWidget>
#include <QUrl>
#include <QVBoxLayout>

#include <utility>

namespace clautolisp {

namespace {

using Then = std::function<void(Sexp)>;

Sexp number(long long value) { return Sexp::makeInt(value); }
Sexp text(const QString& value) { return Sexp::makeString(value.toStdString()); }

int integerAt(const SexpList& arguments, size_t i) {
    return static_cast<int>(arguments.at(i).asInt());
}

// What the user gives as a file or a folder, with the separators of the system.
Sexp path(const QString& name) { return text(QDir::toNativeSeparators(name)); }

// The user must deal with it before anything else; it is in front of the form.
void present(QDialog* dialog) {
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setWindowModality(Qt::ApplicationModal);
    dialog->show();
    dialog->raise();
    dialog->activateWindow();
}

QWidget* owner() {
    QWidget* modal = QApplication::activeModalWidget();
    return modal ? modal : QApplication::activeWindow();
}

// ---- Messages ---------------------------------------------------------------

class MessageBox : public QMessageBox {
public:
    using QMessageBox::QMessageBox;
    // As in Windows, a question whose answers are all something else than Cancel
    // must have one of them.
    bool closable = true;
protected:
    void keyPressEvent(QKeyEvent* event) override {
        if (!closable && event->matches(QKeySequence::Cancel)) event->accept();
        else QMessageBox::keyPressEvent(event);
    }
    void closeEvent(QCloseEvent* event) override {
        if (closable) QMessageBox::closeEvent(event);
        else event->ignore();
    }
};

// (TITLE TEXT BUTTONS DEFAULT ICON HELP): the number of the button.
void showMessage(const SexpList& arguments, Then then) {
    static const QMessageBox::StandardButton kinds[] = {
        QMessageBox::NoButton, QMessageBox::Ok, QMessageBox::Cancel,
        QMessageBox::Abort, QMessageBox::Retry, QMessageBox::Ignore,
        QMessageBox::Yes, QMessageBox::No};
    static const QMessageBox::Icon icons[] = {
        QMessageBox::NoIcon, QMessageBox::Warning, QMessageBox::Information,
        QMessageBox::Question, QMessageBox::Critical};
    const SexpList& buttons = arguments.at(2).asList();
    const int first = integerAt(arguments, 3);
    auto* box = new MessageBox(owner());
    box->setWindowTitle(decodeText(arguments.at(0)));
    box->setTextFormat(Qt::PlainText);
    box->setText(decodeText(arguments.at(1)));
    box->setIcon(icons[qBound(0, integerAt(arguments, 4), 4)]);
    int escape = 0;
    for (size_t i = 0; i < buttons.size(); ++i) {
        const int answer = integerAt(buttons, i);
        QPushButton* button = box->addButton(kinds[qBound(1, answer, 7)]);
        if (static_cast<int>(i) == first) {
            box->setDefaultButton(button);
            button->setFocus();
        }
        if (answer == 2 || buttons.size() == 1) escape = answer;
    }
    box->closable = escape != 0;
    if (escape) box->setEscapeButton(kinds[escape]);
    if (isTrue(arguments.at(5))) {
        // it is there, and nothing answers it
        box->addButton(QMessageBox::Help)->disconnect();
    }
    QObject::connect(box, &QMessageBox::finished, box,
                     [box, escape, then](int) {
        const auto kind = box->standardButton(box->clickedButton());
        int answer = escape;
        for (int i = 1; i <= 7; ++i) {
            if (kinds[i] == kind) answer = i;
        }
        then(number(answer));
    });
    present(box);
}

// ---- Choices ----------------------------------------------------------------

// (TITLE ITEMS INDEX), where an item is a list of texts: the index of the one the
// user takes.
void selectItem(const SexpList& arguments, Then then) {
    auto* dialog = new QDialog(owner());
    dialog->setWindowTitle(decodeText(arguments.at(0)));
    auto* list = new QTreeWidget;
    list->setObjectName("items");
    list->setRootIsDecorated(false);
    list->setUniformRowHeights(true);
    list->header()->hide();
    int columns = 1;
    for (const Sexp& item : arguments.at(1).asList()) {
        QStringList texts;
        for (const Sexp& part : item.asList()) texts.append(decodeText(part));
        columns = qMax(columns, static_cast<int>(texts.size()));
        list->addTopLevelItem(new QTreeWidgetItem(texts));
    }
    list->setColumnCount(columns);
    for (int i = 0; i < columns; ++i) list->resizeColumnToContents(i);
    auto* buttons = new QDialogButtonBox(QDialogButtonBox::Ok |
                                         QDialogButtonBox::Cancel);
    auto* layout = new QVBoxLayout(dialog);
    layout->addWidget(list);
    layout->addWidget(buttons);
    QPushButton* take = buttons->button(QDialogButtonBox::Ok);
    QObject::connect(list, &QTreeWidget::currentItemChanged, take,
                     [take](QTreeWidgetItem* now) { take->setEnabled(now); });
    QObject::connect(list, &QTreeWidget::itemDoubleClicked, dialog,
                     [dialog](QTreeWidgetItem*, int) { dialog->accept(); });
    QObject::connect(buttons, &QDialogButtonBox::accepted, dialog,
                     &QDialog::accept);
    QObject::connect(buttons, &QDialogButtonBox::rejected, dialog,
                     &QDialog::reject);
    QTreeWidgetItem* first = list->topLevelItem(integerAt(arguments, 2));
    take->setEnabled(first);
    if (first) {
        list->setCurrentItem(first);
        list->scrollToItem(first);
    }
    QObject::connect(dialog, &QDialog::finished, dialog, [list, then](int result) {
        const int index = list->indexOfTopLevelItem(list->currentItem());
        then(result == QDialog::Accepted && index >= 0 ? number(index)
                                                       : Sexp::makeNil());
    });
    dialog->resize(qBound(260, list->header()->length() + 60, 700), 360);
    present(dialog);
}

QFileDialog* fileDialog(const QString& title) {
    auto* dialog = new QFileDialog(owner());
    if (!title.isEmpty()) dialog->setWindowTitle(title);
    return dialog;
}

// (FILTER TITLE START): the files, by their full names.
void selectFiles(const SexpList& arguments, Then then) {
    QFileDialog* dialog = fileDialog(decodeText(arguments.at(1)));
    dialog->setFileMode(QFileDialog::ExistingFiles);
    dialog->setOption(QFileDialog::HideNameFilterDetails);
    dialog->setNameFilters(fileFilters(decodeText(arguments.at(0))));
    const QFileInfo start(decodeText(arguments.at(2)).replace('\\', '/'));
    if (start.isDir()) dialog->setDirectory(start.filePath());
    else if (!start.filePath().isEmpty()) {
        if (start.dir().exists()) dialog->setDirectory(start.dir());
        dialog->selectFile(start.fileName());
    }
    QObject::connect(dialog, &QFileDialog::finished, dialog,
                     [dialog, then](int result) {
        SexpList files;
        if (result == QDialog::Accepted) {
            for (const QString& file : dialog->selectedFiles()) {
                files.push_back(path(file));
            }
        }
        then(Sexp::makeList(std::move(files)));
    });
    present(dialog);
}

// (TITLE START): the folder.
void selectFolder(const SexpList& arguments, Then then) {
    QFileDialog* dialog = fileDialog(decodeText(arguments.at(0)));
    dialog->setFileMode(QFileDialog::Directory);
    dialog->setOption(QFileDialog::ShowDirsOnly);
    const QFileInfo start(decodeText(arguments.at(1)).replace('\\', '/'));
    if (start.isDir()) {
        // selected, so that OK takes it
        dialog->setDirectory(start.absolutePath());
        dialog->selectFile(QDir(start.absoluteFilePath()).dirName());
    }
    QObject::connect(dialog, &QFileDialog::finished, dialog,
                     [dialog, then](int result) {
        const QStringList folders = dialog->selectedFiles();
        then(result == QDialog::Accepted && !folders.isEmpty()
                 ? path(folders.first()) : Sexp::makeNil());
    });
    present(dialog);
}

} // namespace

bool askScreen(const QString& function, const SexpList& arguments, Then then) {
    if (function == "MessageBox") showMessage(arguments, std::move(then));
    else if (function == "SelectItem") selectItem(arguments, std::move(then));
    else if (function == "SelectFiles") selectFiles(arguments, std::move(then));
    else if (function == "SelectFolder") selectFolder(arguments, std::move(then));
    else if (function == "OpenURL") {
        const QUrl url = QUrl::fromUserInput(decodeText(arguments.at(0)),
                                             QDir::currentPath());
        then(Sexp::makeBool(url.isValid() && QDesktopServices::openUrl(url)));
    } else if (function == "GetScreenSize") {
        // without what is always on it, such as the task bar
        const QScreen* screen = QGuiApplication::primaryScreen();
        const QSize size = screen ? screen->availableSize() : QSize();
        then(screen ? Sexp::makeList({number(size.width()), number(size.height())})
                    : Sexp::makeNil());
    } else if (function == "GetMouseCoords") {
        const QPoint at = QCursor::pos();
        then(Sexp::makeList({number(at.x()), number(at.y())}));
    } else if (function == "GetFreeSpace") {
        const QStorageInfo disk(decodeText(arguments.at(0)));
        then(disk.isValid() && disk.isReady() ? number(disk.bytesAvailable())
                                              : Sexp::makeNil());
    } else if (function == "GetColor") {
        // as Windows writes it: red is in the lowest byte
        const QColor color = openDclColor(arguments.at(0).asInt(),
                                          QApplication::palette());
        then(number(color.isValid() ? color.red() | color.green() << 8 |
                                          color.blue() << 16
                                    : -1));
    } else {
        return false;
    }
    return true;
}

} // namespace clautolisp
