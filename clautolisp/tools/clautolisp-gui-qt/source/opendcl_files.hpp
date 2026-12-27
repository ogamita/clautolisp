// opendcl_files.hpp -- the file explorer of a file dialog.

#pragma once

#include "opendcl_project.hpp"

#include <QFileDialog>

#include <functional>

class QAbstractItemView;
class QLineEdit;
class QListView;

namespace clautolisp {

// The types of files in FILTER, as Qt wants them. FILTER is what the user sees and
// the patterns, in turn, with | between them; ; separates the patterns. What the
// user sees of each is added to DESCRIPTIONS.
QStringList fileFilters(const QString& filter, QStringList* descriptions = nullptr);

// The dialog of Qt for files, as a part of a form.
class FileExplorer : public QFileDialog {
public:
    FileExplorer(const OpenDclObject& spec, QWidget* parent);
    // What the form has on the right and below.
    QSize border;
    void applyProperty(const OpenDclObject& spec, const QString& key);
    QListView* list() const;
    QAbstractItemView* view() const;    // the list, or that with details
    QStringList selectedNames() const;  // without their folder
    QString folder() const;
    QString name() const;               // what is typed or selected
    QString path() const;
    // Whether several files can be selected.
    bool several() const { return fileMode() == QFileDialog::ExistingFiles; }
    void done(int result) override;     // it does not close: the form decides
    void accept() override;
    std::function<void(int)> decided;
    std::function<void()> selectionChanged, helpWanted;
    std::function<void(const QString&)> typeChanged, folderChanged;
private:
    QStringList descriptions_;          // of the types of files
    bool mustExist_ = true, folderMustExist_ = true, askToCreate_ = true;
    QLineEdit* edit() const;
    void applyFilter(const QString& filter);
    void chooseFilter(const QString& name);
    void showPart(const char* part, bool shown);
};

} // namespace clautolisp
