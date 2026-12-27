#pragma once
//
// The widget of the OpenDCL trees.

#include "sexp.hpp"

#include <QHash>
#include <QImage>
#include <QPointer>
#include <QSet>
#include <QTreeWidget>
#include <QVector>

#include <functional>

class QLineEdit;
class QTimer;

namespace clautolisp {

// An item, with the number clautolisp knows it by, and the numbers of its images:
// as it is usually, when it is selected, and when what is under it shows.
class TreeItem : public QTreeWidgetItem {
public:
    explicit TreeItem(long long number) : id(number) {}
    const long long id;
    int image = -1, selectedImage = -1, openImage = -1;
    int rank = 0;                       // among the items of its parent, to sort them
    bool operator<(const QTreeWidgetItem& other) const override {
        return rank < static_cast<const TreeItem&>(other).rank;
    }
};

class Tree : public QTreeWidget {
public:
    explicit Tree(QWidget* parent);

    // What to say to the program: an event; a value the user has changed; an event
    // whose handler comes first; a key, KeyDown or KeyUp. And whether Enter and Esc
    // are for the program.
    std::function<void(const QString&, SexpList)> event_;
    std::function<void(const QString&, const Sexp&)> changed_;
    std::function<void(const QString&, SexpList,
                       std::function<void(const Sexp&)>)> ask_;
    std::function<void(const QKeyEvent&)> key_;
    std::function<bool()> wantsAllKeys_;

    void setImages(const QVector<QImage>& images);
    void setBranches(bool lines, bool buttons, bool atRoot);
    void setEditable(bool editable) { editable_ = editable; }
    void setShowSelectAlways(bool show);
    void setSingleExpand(bool single) { singleExpand_ = single; }
    // What the program has done: see "Changes" in wire-protocol.org.
    void applyChanges(const SexpList& changes);

    TreeItem* itemNumber(long long id) const { return items_.value(id); }
    TreeItem* itemWithText(const QString& text) const;
    // The first one that shows, null if there is none; how many there is room for.
    TreeItem* firstVisible() const;
    int visibleCount() const;
    bool startEditing(TreeItem* item);
    bool endEditing(bool keep);         // false when nothing is edited
    QLineEdit* editor() const { return editor_; }

    // Where the image and the text of ITEM are in the viewport; its button.
    QRect labelRect(const QTreeWidgetItem* item) const;
    QRect buttonRect(const QTreeWidgetItem* item) const;
    // The item at the height of AT.
    TreeItem* rowAt(QPoint at) const;
    // The button of the mouse was for dragging, not for a click.
    void forgetPress() { pressed_ = false; }
    // For what draws the items.
    bool hasImages() const { return !images_.isEmpty(); }
    QPixmap pixmapOf(const TreeItem& item) const;
    bool showsSelection() const { return showSelectAlways_ || hasFocus(); }

    bool eventFilter(QObject* object, QEvent* event) override;

protected:
    void drawBranches(QPainter* painter, const QRect& rect,
                      const QModelIndex& index) const override;
    void mousePressEvent(QMouseEvent* event) override;
    void mouseReleaseEvent(QMouseEvent* event) override;
    void mouseDoubleClickEvent(QMouseEvent* event) override;
    void mouseMoveEvent(QMouseEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
    void keyReleaseEvent(QKeyEvent* event) override;
    void focusInEvent(QFocusEvent* event) override;
    void focusOutEvent(QFocusEvent* event) override;
    void resizeEvent(QResizeEvent* event) override;
    void showEvent(QShowEvent* event) override;
    void scrollContentsBy(int dx, int dy) override;

private:
    QVector<QPixmap> images_;
    QHash<long long, TreeItem*> items_;
    QSet<long long> waiting_;           // the program was asked before they open
    bool lines_ = true, buttons_ = true;
    bool editable_ = false, showSelectAlways_ = false, singleExpand_ = false;
    bool quiet_ = false;                // the program changes it
    bool pressed_ = false;
    long long scrollTo_ = 0;            // once it is shown
    bool scrollToTop_ = false;
    QTimer* editTimer_;                 // a click on what is selected, not two
    QPointer<QLineEdit> editor_;
    long long edited_ = 0;

    void applyChange(const SexpList& change);
    void forget(QTreeWidgetItem* item);
    void scrollItem(TreeItem* item, bool top);
    // The user does these.
    void open(TreeItem* item, bool opened);
    void selectByMouse(TreeItem* item);
    void placeEditor();
};

} // namespace clautolisp
