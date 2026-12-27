#pragma once
//
// The widgets of the OpenDCL combo boxes and list boxes.

#include "sexp.hpp"

#include <QColor>
#include <QComboBox>
#include <QLineEdit>
#include <QListWidget>

#include <functional>
#include <optional>

namespace clautolisp {

// A combo box whose list appears when the user asks for it.
class ComboBox : public QComboBox {
public:
    explicit ComboBox(QWidget* parent);
    std::function<void()> dropDown;     // called when the list is to appear
    std::function<void()> closed;       // called when it has disappeared
    int topIndex = -1;                  // to scroll to when it does

    void showPopup() override;
    void hidePopup() override;
    void setItems(const QStringList& items);
    // Show beside each item its colour, or its lineweight in hundredths of a
    // millimetre.
    void showColors(const QList<long long>& colors);
    void showLineweights(const QList<long long>& weights);
    // Show beside each layer that there is its colour, whether it is on, and thawed.
    struct Layer { QColor color; bool off, frozen; };
    void showLayers(const QList<std::optional<Layer>>& layers);
    // Show beside the item I the image PLACES[I].image of IMAGES, or none; the
    // one selected has another.
    struct ImagePlace { int image, whenSelected, indent; };
    void showImages(const QVector<QImage>& images,
                    const QVector<ImagePlace>& places);
private:
    QVector<QImage> images_;
    QVector<ImagePlace> places_;
    void updateImages();
};

// A combo box whose list is always there, below its edit box.
class SimpleCombo : public QWidget {
public:
    explicit SimpleCombo(QWidget* parent);
    QLineEdit* const line;
    QListWidget* const list;
};

class ListBox : public QListWidget {
public:
    using QListWidget::QListWidget;
    int topIndex = -1;                  // to scroll to when it is shown
protected:
    void showEvent(QShowEvent* event) override;
};

// The layer that (COLOUR OFF FROZEN) tells of; nothing when it is something else.
std::optional<ComboBox::Layer> decodeLayer(const Sexp& state,
                                           const QPalette& palette);
QPixmap layerPicture(const ComboBox::Layer& layer);

// The list, or null, and the edit box, or null, of the widget of a combo box or
// of a list box.
QAbstractItemView* listOf(QWidget* widget);
QLineEdit* editOf(QWidget* widget);

} // namespace clautolisp
