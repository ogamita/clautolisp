// The OpenDCL list of the drawings in a folder, with their previews. The rest of
// it is that of a list box.

#include "dwg_preview.hpp"
#include "opendcl_form.hpp"
#include "opendcl_lists.hpp"

#include <QPainter>
#include <QStyle>
#include <QStyledItemDelegate>

namespace clautolisp {

namespace {

enum { DrawingRole = Qt::UserRole + 10, PreviewRole, HeightRole };

const int folderHeight = 17, iconSize = 16;

class DrawingDelegate : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;

    QSize sizeHint(const QStyleOptionViewItem& option,
                   const QModelIndex& index) const override {
        return QSize(iconSize + 4 + option.fontMetrics.horizontalAdvance(
                                        index.data().toString()),
                     index.data(HeightRole).toInt());
    }

    void paint(QPainter* painter, const QStyleOptionViewItem& option,
               const QModelIndex& index) const override {
        const bool selected = option.state & QStyle::State_Selected;
        const QPalette& palette = option.palette;
        const QColor back = palette.color(selected ? QPalette::Highlight
                                                   : QPalette::Base);
        const QRect& rect = option.rect;
        painter->save();
        painter->setClipRect(rect);
        painter->fillRect(rect, back);
        const bool drawing = index.data(DrawingRole).toBool();
        const QStyle* style = option.widget->style();
        style->standardIcon(drawing ? QStyle::SP_FileIcon : QStyle::SP_DirIcon)
            .paint(painter, rect.left() + 1, rect.top() + 1 - (drawing ? 0 : 1),
                   iconSize, iconSize);
        const QRect text = rect.adjusted(iconSize + 2, drawing ? 2 : 0, 0, 0);
        if (drawing) {
            drawPreview(*painter,
                        text.adjusted(0, option.fontMetrics.height() + 1, 0, -2),
                        index.data(PreviewRole).value<QImage>(), back);
        }
        painter->setFont(option.font);
        painter->setPen(palette.color(selected ? QPalette::HighlightedText
                                               : QPalette::Text));
        painter->drawText(text, Qt::AlignTop | Qt::AlignLeft | Qt::TextSingleLine,
                          index.data().toString());
        painter->restore();
    }
};

// FOLDER and NAME, with the separator that FOLDER uses.
QString pathIn(const QString& folder, const QString& name) {
    const QChar separator = folder.contains('/') || !folder.contains('\\')
        ? '/' : '\\';
    return folder.endsWith(separator) ? folder + name
                                      : folder + separator + name;
}

} // namespace

void FormPane::makeDrawingList(Control& control) {
    makeListBox(control);
    auto* list = static_cast<ListBox*>(control.widget);
    list->setItemDelegate(new DrawingDelegate(list));
}

void FormPane::decorateDrawings(Control& control) {
    auto* list = static_cast<ListBox*>(control.widget);
    const OpenDclObject& spec = control.spec;
    const QString folder = spec.text("Folder");
    const int height = static_cast<int>(
        qBound(0LL, spec.integer("RowHeight"), 10000LL));
    SexpList kinds;
    auto data = spec.properties.constFind("itemdata");
    if (data != spec.properties.constEnd()) kinds = data->value.asList();
    for (int i = 0; i < list->count(); ++i) {
        QListWidgetItem* item = list->item(i);
        const bool drawing = i < int(kinds.size()) && kinds[i].asInt() == 1;
        item->setData(DrawingRole, drawing);
        if (!drawing) {
            item->setData(HeightRole, folderHeight);
            continue;
        }
        QImage preview = item->data(PreviewRole).value<QImage>();
        if (preview.isNull()) {
            preview = dwgPreview(pathIn(folder, item->text()));
            item->setData(PreviewRole, preview);
        }
        // room for the name
        item->setData(HeightRole, height > 0 ? height
                      : (preview.isNull() ? 100 : preview.height()) + 25);
    }
}

void FormPane::drawingListDoubleClicked(Control& control, QListWidgetItem* item) {
    if (item && !item->data(DrawingRole).toBool()) {
        const Sexp folder = Sexp::makeString(
            pathIn(control.spec.text("Folder"), item->text()).toStdString());
        // clautolisp then gives what is in it
        userChanged(control, "Folder", folder);
        userEvent(control, "FolderChanged", {folder});
    }
    userEvent(control, "DblClicked");
}

} // namespace clautolisp
