// opendcl_browser.hpp -- the html and the animation controls.

#pragma once

#include "avi.hpp"

#include <QFrame>
#include <QHash>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPointer>
#include <QTextBrowser>
#include <QTimer>
#include <QUrl>

#include <functional>

namespace clautolisp {

// A page of HTML, as well as QTextBrowser can show it: without scripts, frames and
// most of CSS. A page that comes from the network sees nothing of this machine.
class HtmlView : public QTextBrowser {
public:
    explicit HtmlView(QWidget* parent);
    ~HtmlView() override { stopLoading(); }
    // Go to TEXT, a file or what a user types in a browser.
    void navigate(const QString& text);
    // Go to another page of the history: -1 back, 1 forwards.
    void go(int steps);
    void refresh();
    void stopLoading();
    bool busy() const { return soon_ || page_ || !waiting_.isEmpty(); }
    bool offline = false;
    QUrl url() const { return url_; }
    QString title() const;
    // The file that is shown, or its URL when it is not a file.
    QString fullName() const;
    // What is in the body of the page.
    QString body() const;
    // Replace OLD in the text of the body, not in the tags.
    void replaceText(const QString& old, const QString& text);
    void setCode(const QString& code);
    // Called with "NavigationComplete", then "DocumentComplete", and the URL.
    std::function<void(const QString&, const QString&)> arrived;
protected:
    QVariant loadResource(int type, const QUrl& name) override;
private:
    QNetworkAccessManager network_;
    QUrl url_;
    QString code_;
    QList<QUrl> history_;
    int place_ = -1;
    bool soon_ = false;                 // a page that needs no network
    int visit_ = 0;                     // a number for each page
    QPointer<QNetworkReply> page_;
    QHash<QUrl, QPointer<QNetworkReply>> waiting_;
    QHash<QUrl, QByteArray> resources_; // empty for what cannot be had
    QByteArray resource(const QUrl& name);
    void open(const QUrl& url);
    void show(const QUrl& url, const QByteArray& bytes, const QString& type);
    void showError(const QUrl& url, const QString& why);
    void finish(const QUrl& url);
    void render();
    void complete();
    void fetch(const QUrl& url);
    QNetworkReply* get(const QUrl& url);
    void forget();
};

// The pictures of an .avi file, one after the other.
class AnimationView : public QFrame {
public:
    explicit AnimationView(QWidget* parent);
    // Show FILE and play it for ever. Return whether this can be done.
    bool open(const QString& file);
    bool play(int first, int last, int times);  // -1: the last one, for ever
    bool seek(int frame);
    bool stop();
    bool close();
protected:
    void paintEvent(QPaintEvent* event) override;
private:
    AviClip clip_;
    QTimer timer_;
    int first_ = 0, last_ = 0, frame_ = 0, times_ = 0;
    QRgb transparent_ = 0;              // the colour of the first point
    void step();
};

} // namespace clautolisp
