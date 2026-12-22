// opendcl_files.cpp -- the file explorer of a file dialog. See opendcl_files.hpp.

#include "opendcl_files.hpp"
#include "opendcl_form.hpp"

#include <QAbstractButton>
#include <QAbstractItemView>
#include <QComboBox>
#include <QDialogButtonBox>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemModel>
#include <QItemSelectionModel>
#include <QLabel>
#include <QLineEdit>
#include <QListView>
#include <QMessageBox>
#include <QPushButton>
#include <QRegularExpression>

#include <stdexcept>
#include <utility>

namespace clautolisp {

namespace {

QString withSlashes(QString path) { return path.replace('\\', '/'); }

} // namespace

FileExplorer::FileExplorer(const OpenDclObject& spec, QWidget* parent)
    : QFileDialog(parent) {
    // before anything makes the one of the system
    setOption(DontUseNativeDialog);
    setWindowFlags(Qt::Widget);
    setSizeGripEnabled(false);
    setViewMode(List);
    // the types are shown as the program has written them
    setOption(HideNameFilterDetails);
    const bool open = spec.integer("FileExplorerStyle", 1) != 0;
    setAcceptMode(open ? AcceptOpen : AcceptSave);
    if (open) {
        mustExist_ = spec.flag("FileMustExist", true);
        askToCreate_ = spec.flag("CreationPrompt", true);
        setFileMode(spec.flag("MultipleSelection") ? ExistingFiles
                    : mustExist_ ? ExistingFile : AnyFile);
    } else {
        mustExist_ = askToCreate_ = false;
        setFileMode(AnyFile);
        setOption(DontConfirmOverwrite, !spec.flag("OverwritePrompt", true));
    }
    folderMustExist_ = spec.flag("PathMustExist", true);
    applyFilter(spec.text("Filter"));
    showPart("fileNameLabel", spec.flag("ShowNameLabel", true));
    showPart("fileNameEdit", spec.flag("ShowNameTextBox", true));
    showPart("fileTypeLabel", spec.flag("ShowTypeLabel", true));
    showPart("fileTypeCombo", spec.flag("ShowTypeComboBox", true));
    if (auto* box = findChild<QDialogButtonBox*>("buttonBox")) {
        if (spec.flag("ShowHelp", true)) {
            QPushButton* help = box->addButton(QDialogButtonBox::Help);
            connect(help, &QPushButton::clicked, this,
                    [this]() { if (helpWanted) helpWanted(); });
        }
        for (QAbstractButton* button : box->buttons()) {
            const auto role = box->buttonRole(button);
            if (role == QDialogButtonBox::AcceptRole) {
                button->setVisible(spec.flag("ShowOK", true));
            } else if (role == QDialogButtonBox::RejectRole) {
                button->setVisible(spec.flag("ShowCancel", true));
            }
        }
    }
    connect(list()->selectionModel(), &QItemSelectionModel::selectionChanged,
            this, [this]() { if (selectionChanged) selectionChanged(); },
            Qt::QueuedConnection);      // once the name is up to date
    if (auto* types = findChild<QComboBox*>("fileTypeCombo")) {
        connect(types, &QComboBox::activated, this, [this](int index) {
            if (typeChanged) typeChanged(descriptions_.value(index));
        });
    }
    if (auto* model = findChild<QFileSystemModel*>("qt_filesystem_model")) {
        connect(model, &QFileSystemModel::rootPathChanged, this,
                [this](const QString& path) {
            if (isVisible() && folderChanged) folderChanged(QDir::toNativeSeparators(path));
        });
    }
}

QListView* FileExplorer::list() const {
    auto* list = findChild<QListView*>("listView");
    if (!list) throw std::runtime_error("the file dialog of Qt has no list");
    return list;
}

QAbstractItemView* FileExplorer::view() const {
    auto* details = findChild<QAbstractItemView*>("treeView");
    if (details && details->isVisible()) return details;
    return list();
}

QLineEdit* FileExplorer::edit() const {
    auto* edit = findChild<QLineEdit*>("fileNameEdit");
    if (!edit) throw std::runtime_error("the file dialog of Qt has no name");
    return edit;
}

void FileExplorer::showPart(const char* part, bool shown) {
    if (auto* widget = findChild<QWidget*>(part)) widget->setVisible(shown);
}

QStringList fileFilters(const QString& filter, QStringList* descriptions) {
    const QStringList parts = filter.split('|');
    QStringList filters, shown;
    for (qsizetype i = 0; i + 1 < parts.size(); i += 2) {
        QStringList patterns;
        for (QString pattern : parts[i + 1].split(';', Qt::SkipEmptyParts)) {
            pattern = pattern.trimmed();
            // files without an extension too, as in Windows
            patterns.append(pattern == "*.*" ? "*" : pattern);
        }
        if (patterns.isEmpty()) continue;
        shown.append(parts[i]);
        filters.append(parts[i] + " (" + patterns.join(' ') + ")");
    }
    if (filters.isEmpty()) {
        shown = QStringList{QFileDialog::tr("All files")};
        filters = QStringList{shown.first() + " (*)"};
    }
    if (descriptions) *descriptions = shown;
    return filters;
}

void FileExplorer::applyFilter(const QString& filter) {
    setNameFilters(fileFilters(filter, &descriptions_));
}

// Select the first type that NAME has.
void FileExplorer::chooseFilter(const QString& name) {
    if (name.isEmpty()) return;
    for (const QString& filter : nameFilters()) {
        const QString patterns = filter.mid(filter.lastIndexOf('(') + 1)
                                     .chopped(1);
        for (const QString& pattern : patterns.split(' ', Qt::SkipEmptyParts)) {
            const QRegularExpression matches(
                QRegularExpression::wildcardToRegularExpression(pattern),
                QRegularExpression::CaseInsensitiveOption);
            if (matches.match(name).hasMatch()) {
                selectNameFilter(filter);
                return;
            }
        }
    }
}

void FileExplorer::applyProperty(const OpenDclObject& spec, const QString& key) {
    if (key == "filter") {
        applyFilter(spec.text("Filter"));
    } else if (key == "start") {
        // a folder, which ends with a slash, or a file; then the extension to add
        const SexpList what = spec.properties.value(key).value.asList();
        const QString start = withSlashes(decodeText(what.at(0)));
        const qsizetype slash = start.lastIndexOf('/');
        const QString folder = slash < 0 ? QString() : start.left(slash + 1);
        const QString name = start.mid(slash + 1);
        if (!folder.isEmpty() && QDir(folder).exists()) {
            setDirectory(QDir(folder).absolutePath());
        }
        edit()->setText(name);
        chooseFilter(name);
        QString extension = decodeText(what.at(1));
        while (extension.startsWith('.')) extension.remove(0, 1);
        setDefaultSuffix(extension);
    }
}

QStringList FileExplorer::selectedNames() const {
    QStringList names;
    for (const QModelIndex& index : list()->selectionModel()->selectedIndexes()) {
        if (index.column() == 0) names.append(index.data().toString());
    }
    return names;
}

QString FileExplorer::folder() const {
    return QDir::toNativeSeparators(directory().absolutePath());
}

QString FileExplorer::path() const {
    const QString typed = edit()->text();
    if (typed.isEmpty()) return QString();
    const QStringList files = selectedFiles();
    return files.isEmpty() ? QString() : QDir::toNativeSeparators(files.first());
}

QString FileExplorer::name() const { return QFileInfo(path()).fileName(); }

void FileExplorer::accept() {
    // Qt would add the default extension to the name of a folder.
    const QString typed = withSlashes(edit()->text().trimmed());
    if (typed.isEmpty()) return;
    const QFileInfo folder(directory(), typed);
    if (folder.isDir()) {
        setDirectory(QDir::cleanPath(folder.absoluteFilePath()));
        edit()->clear();
        return;
    }
    const QString file = path();
    if (file.isEmpty()) return;
    const QFileInfo info(file);
    if (!info.exists()) {
        if (folderMustExist_ && !info.absoluteDir().exists()) {
            QMessageBox::warning(this, window()->windowTitle(),
                                 tr("%1\nThis folder does not exist.")
                                     .arg(QDir::toNativeSeparators(
                                         info.absolutePath())));
            return;
        }
        // Qt says it by itself when the file has to exist
        if (fileMode() == AnyFile && askToCreate_ &&
            QMessageBox::question(this, window()->windowTitle(),
                                  tr("%1\nThis file does not exist. Create it?")
                                      .arg(file)) != QMessageBox::Yes) {
            return;
        }
    }
    QFileDialog::accept();              // which calls done, or opens a folder
}

void FileExplorer::done(int result) {
    if (decided) decided(result == QDialog::Accepted ? 1 : 2);
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::makeFileExplorer(Control& control) {
    const OpenDclObject& spec = control.spec;
    auto* files = new FileExplorer(spec, this);
    Control* self = &control;
    const OpenDclObject& form = spec_.itself;
    files->border = QSize(
        qMax(0LL, form.integer("Width") - spec.integer("Width")),
        qMax(0LL, form.integer("Height") - spec.integer("Height")));
    files->selectionChanged = [this, self, files,
                               last = QStringList()]() mutable {
        const QStringList names = files->selectedNames();
        const int count = static_cast<int>(names.size());
        // Qt can say the same twice
        const QStringList now = QStringList{files->folder()} + names;
        if (std::exchange(last, now) == now) return;
        userEvent(*self, "SelChanged",
                  {Sexp::makeInt(count ? count : -1),
                   Sexp::makeString(count == 1 ? files->path().toStdString()
                                               : std::string())});
    };
    files->typeChanged = [this, self](const QString& type) {
        userEvent(*self, "TypeChanged", {Sexp::makeString(type.toStdString())});
    };
    files->folderChanged = [this, self](const QString& folder) {
        userEvent(*self, "FolderChanged",
                  {Sexp::makeString(folder.toStdString())});
    };
    files->decided = [this](int status) {
        auto* dialog = qobject_cast<QDialog*>(window());
        if (!dialog) return;
        if (status == 1) dialog->accept();
        else dialog->reject();
    };
    files->helpWanted = [this]() {
        const QString name = spec_.itself.eventName("Help");
        if (!name.isEmpty()) reporter_.event(fid_, 0, name, {});
    };
    control.widget = files;
}

QSize FormPane::leastSize() const {
    for (const auto& control : controls_) {
        if (auto* files = dynamic_cast<FileExplorer*>(control->widget)) {
            return files->minimumSizeHint() + files->border;
        }
    }
    return {1, 1};
}

void FormPane::reportFiles() {
    for (auto& control : controls_) {
        auto* files = dynamic_cast<FileExplorer*>(control->widget);
        if (!files) continue;
        SexpList names;
        const QString path = files->path();
        if (files->several()) {
            for (const QString& file : files->selectedFiles()) {
                names.push_back(Sexp::makeString(
                    QDir::toNativeSeparators(file).toStdString()));
            }
        } else if (!path.isEmpty()) {
            names.push_back(Sexp::makeString(path.toStdString()));
        }
        userChanged(*control, "Files", Sexp::makeList(std::move(names)));
    }
}

Sexp FormPane::callFileExplorer(Control& control, const QString& name,
                                const SexpList& arguments) {
    auto* files = static_cast<FileExplorer*>(control.widget);
    auto form = [](const QString& text) {
        return Sexp::makeString(text.toStdString());
    };
    if (name == "getfilename") return form(files->name());
    if (name == "getfiletitle") {
        return form(QFileInfo(files->name()).completeBaseName());
    }
    if (name == "getfileext") return form(QFileInfo(files->name()).suffix());
    if (name == "getpathname") return form(files->path());
    if (name == "getfolderpath") return form(files->folder());
    if (name == "getfoldername") {
        return form(files->directory().dirName());
    }
    if (name == "getselcount") {
        return Sexp::makeInt(static_cast<long long>(files->selectedNames().size()));
    }
    if (name == "getfilenamelist") {
        SexpList names;
        for (const QString& file : files->selectedNames()) {
            names.push_back(form(file));
        }
        return Sexp::makeList(std::move(names));
    }
    if (name == "setokbuttontext") {
        files->setLabelText(QFileDialog::Accept, decodeText(arguments.at(0)));
        return Sexp::makeBool(true);
    }
    throw std::invalid_argument("no such function");
}

} // namespace clautolisp
