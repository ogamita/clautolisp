#pragma once
//
// The widgets of the OpenDCL combo boxes and list boxes.

#include <QComboBox>
#include <QLineEdit>
#include <QListWidget>

#include <functional>

namespace clautolisp {

// A combo box whose list appears when the user asks for it.
class ComboBox : public QComboBox {
public:
    using QComboBox::QComboBox;
    std::function<void()> dropDown;     // called when the list is to appear
    int topIndex = -1;                  // to scroll to when it does

    void showPopup() override;
    void setItems(const QStringList& items);
    // Show beside each item its colour, or its lineweight in hundredths of a
    // millimetre.
    void showColors(const QList<long long>& colors);
    void showLineweights(const QList<long long>& weights);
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

// The list, or null, and the edit box, or null, of the widget of a combo box or
// of a list box.
QAbstractItemView* listOf(QWidget* widget);
QLineEdit* editOf(QWidget* widget);

} // namespace clautolisp
