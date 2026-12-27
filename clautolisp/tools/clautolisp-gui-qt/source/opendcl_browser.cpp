// opendcl_browser.cpp -- the html and the animation controls. See
// opendcl_browser.hpp.

#include "opendcl_browser.hpp"
#include "opendcl_form.hpp"

#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QPainter>
#include <QScrollBar>
#include <QStringDecoder>
#include <QTextDocument>

#include <algorithm>
#include <stdexcept>
#include <utility>

namespace clautolisp {

namespace {

constexpr qint64 largestReply = 20 * 1024 * 1024;
constexpr qsizetype mostResources = 200;
constexpr int patience = 30000;         // milliseconds without news

bool isRemote(const QUrl& url) {
    return url.scheme() == "http" || url.scheme() == "https";
}

QByteArray readFile(const QString& name, bool* ok = nullptr) {
    QFile file(name);
    // not a folder or a device
    const bool good = QFileInfo(name).isFile() && file.size() <= largestReply &&
                      file.open(QIODevice::ReadOnly);
    if (ok) *ok = good;
    return good ? file.readAll() : QByteArray();
}

// The text in BYTES. CHARSET is what the server says, if it does.
QString decodePage(const QByteArray& bytes, const QString& charset) {
    if (!charset.isEmpty()) {
        QStringDecoder said(charset.toLatin1().constData());
        if (said.isValid()) return said(bytes);
    }
    // what the page says, else UTF-8 if it can be that
    if (bytes.left(2048).toLower().contains("charset")) {
        QStringDecoder said = QStringDecoder::decoderForHtml(bytes);
        if (said.isValid()) return said(bytes);
    } else {
        const auto encoding = QStringConverter::encodingForData(bytes);
        QStringDecoder decoder(encoding.value_or(QStringConverter::Utf8));
        const QString text = decoder(bytes);
        if (!decoder.hasError()) return text;
    }
    return QString::fromLatin1(bytes);
}

// The place of what is in the body of CODE.
std::pair<qsizetype, qsizetype> bodyOf(const QString& code) {
    qsizetype start = 0, end = code.size();
    qsizetype body = code.indexOf("<body", 0, Qt::CaseInsensitive);
    if (body >= 0) {
        body = code.indexOf('>', body);
        start = body < 0 ? end : body + 1;
    } else {
        const qsizetype head = code.indexOf("</head>", 0, Qt::CaseInsensitive);
        if (head >= 0) start = head + 7;
    }
    for (const char* tag : {"</html", "</body"}) {
        const qsizetype close = code.lastIndexOf(QLatin1String(tag), -1,
                                                 Qt::CaseInsensitive);
        if (close >= start) end = std::min(end, close);
    }
    return {start, end};
}

} // namespace

// ---- HtmlView ---------------------------------------------------------------

HtmlView::HtmlView(QWidget* parent) : QTextBrowser(parent) {
    setOpenLinks(false);
    setUndoRedoEnabled(false);
    connect(this, &QTextBrowser::anchorClicked, this, [this](const QUrl& link) {
        const QUrl url = url_.resolved(link);
        if (url.scheme() == "mailto") {
            QDesktopServices::openUrl(url);
        } else if (isRemote(url) ||
                   (!isRemote(url_) &&
                    (url.isLocalFile() || url.scheme() == "about" ||
                     url.scheme().isEmpty()))) {
            open(url);
        }
    });
}

void HtmlView::navigate(const QString& text) {
    QString name = text.trimmed();
    if (name.isEmpty()) name = "about:blank";
    const QFileInfo file(name);
    QUrl url;
    if (file.exists()) {
        url = QUrl::fromLocalFile(file.absoluteFilePath());
    } else if (name.startsWith("about:", Qt::CaseInsensitive)) {
        url = QUrl(name.toLower());
    } else {
        url = QUrl::fromUserInput(name, QDir::currentPath());
    }
    open(url);
}

void HtmlView::open(const QUrl& url) {
    history_.resize(place_ + 1);
    history_.append(url);
    ++place_;
    go(0);
}

void HtmlView::go(int steps) {
    if (place_ + steps < 0 || place_ + steps >= history_.size()) return;
    place_ += steps;
    const QUrl url = history_[place_];
    // another place in the same page
    if (url != url_ && url.hasFragment() && !busy() &&
        url.adjusted(QUrl::RemoveFragment) ==
            url_.adjusted(QUrl::RemoveFragment)) {
        url_ = url;
        scrollToAnchor(url.fragment(QUrl::FullyDecoded));
        finish(url);
        return;
    }
    stopLoading();
    forget();
    const int visit = ++visit_;
    if (!isRemote(url)) {
        // After what the program is doing, as for a page of the network.
        soon_ = true;
        QTimer::singleShot(0, this, [this, url, visit]() {
            if (visit != visit_) return;
            soon_ = false;
            if (url.scheme() == "about" || url.isEmpty()) {
                show(url, {}, "text/html");
                return;
            }
            bool ok = false;
            const QByteArray bytes = readFile(url.toLocalFile(), &ok);
            if (!ok) {
                showError(url, "The file cannot be read.");
                return;
            }
            show(url, bytes, QMimeDatabase()
                                 .mimeTypeForFile(url.toLocalFile()).name());
        });
        return;
    }
    if (offline) {
        soon_ = true;
        QTimer::singleShot(0, this, [this, url, visit]() {
            if (visit != visit_) return;
            soon_ = false;
            showError(url, "The control is offline.");
        });
        return;
    }
    QNetworkReply* reply = get(url);
    page_ = reply;
    connect(reply, &QNetworkReply::finished, this, [this, reply, visit, url]() {
        reply->deleteLater();
        if (visit != visit_) return;
        page_ = nullptr;
        const QByteArray bytes = reply->readAll();
        // The page of an error says more than the error.
        if (reply->error() != QNetworkReply::NoError && bytes.isEmpty()) {
            showError(url, reply->errorString());
            return;
        }
        QUrl last = reply->url();
        if (!last.hasFragment()) last.setFragment(
            url.hasFragment() ? url.fragment() : QString());
        show(last, bytes,
             reply->header(QNetworkRequest::ContentTypeHeader).toString());
    });
}

QNetworkReply* HtmlView::get(const QUrl& url) {
    QNetworkRequest request(url);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute,
                         QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setTransferTimeout(patience);
    QNetworkReply* reply = network_.get(request);
    connect(reply, &QNetworkReply::downloadProgress, reply,
            [reply](qint64 received, qint64) {
        if (received > largestReply) reply->abort();
    });
    return reply;
}

void HtmlView::forget() {
    ++visit_;
    resources_.clear();
}

void HtmlView::stopLoading() {
    ++visit_;                           // whatever comes is too late
    soon_ = false;
    if (page_) page_->abort();
    page_ = nullptr;
    const auto waiting = std::exchange(waiting_, {});
    for (const auto& reply : waiting) {
        if (reply) reply->abort();
    }
}

void HtmlView::refresh() {
    if (place_ >= 0) go(0);
}

void HtmlView::showError(const QUrl& url, const QString& why) {
    show(url, ("<html><head><title>" + tr("No page") + "</title></head><body><p>" +
               url.toDisplayString().toHtmlEscaped() + "</p><p>" +
               why.toHtmlEscaped() + "</p></body></html>").toUtf8(),
         "text/html; charset=utf-8");
}

void HtmlView::show(const QUrl& url, const QByteArray& bytes,
                    const QString& contents) {
    const QString type = contents.section(';', 0, 0).trimmed().toLower();
    const QString charset = contents.section("charset=", 1, 1)
                                .section(';', 0, 0).remove('"').trimmed();
    url_ = url;
    if (type.startsWith("image/")) {
        resources_[url] = bytes;
        code_ = "<html><body><img src=\"" + url.toString().toHtmlEscaped() +
                "\"></body></html>";
    } else if (type.isEmpty() || type.contains("html") || type.contains("xml")) {
        code_ = decodePage(bytes, charset);
    } else if (type.startsWith("text/")) {
        code_ = "<html><body><pre>" + decodePage(bytes, charset).toHtmlEscaped() +
                "</pre></body></html>";
    } else {
        code_ = "<html><body><p>" +
                (tr("This cannot be shown: ") + type).toHtmlEscaped() +
                "</p></body></html>";
    }
    render();
    if (url.hasFragment()) scrollToAnchor(url.fragment(QUrl::FullyDecoded));
    if (arrived) arrived("NavigationComplete", url.toString(QUrl::FullyEncoded));
    if (waiting_.isEmpty()) complete();
}

void HtmlView::finish(const QUrl& url) {
    const QString name = url.toString(QUrl::FullyEncoded);
    if (arrived) arrived("NavigationComplete", name);
    if (arrived) arrived("DocumentComplete", name);
}

void HtmlView::complete() {
    if (arrived) arrived("DocumentComplete", url_.toString(QUrl::FullyEncoded));
}

void HtmlView::render() {
    const int x = horizontalScrollBar()->value();
    const int y = verticalScrollBar()->value();
    setHtml(code_);
    horizontalScrollBar()->setValue(x);
    verticalScrollBar()->setValue(y);
}

QVariant HtmlView::loadResource(int type, const QUrl& name) {
    const QByteArray bytes = resource(name);
    if (type != QTextDocument::ImageResource || !isRemote(url_)) return bytes;
    // Without an image, Qt would look for a file of this name on this machine.
    QImage image = QImage::fromData(bytes);
    if (image.isNull()) {
        image = QImage(1, 1, QImage::Format_ARGB32);
        image.fill(Qt::transparent);
    }
    return image;
}

QByteArray HtmlView::resource(const QUrl& name) {
    if (name.scheme() == "data") {
        const QByteArray data = name.path(QUrl::FullyEncoded).toLatin1();
        const qsizetype comma = data.indexOf(',');
        const QByteArray bytes =
            QByteArray::fromPercentEncoding(data.mid(comma + 1));
        return data.left(qMax<qsizetype>(comma, 0)).endsWith(";base64")
            ? QByteArray::fromBase64(bytes) : bytes;
    }
    const QUrl url = url_.resolved(name).adjusted(QUrl::RemoveFragment);
    const auto known = resources_.constFind(url);
    if (known != resources_.cend()) return *known;
    if (isRemote(url)) {
        if (!offline) fetch(url);
        return QByteArray();
    }
    if (isRemote(url_) || !url.isLocalFile()) return QByteArray();
    return resources_[url] = readFile(url.toLocalFile());
}

void HtmlView::fetch(const QUrl& url) {
    if (waiting_.contains(url) || waiting_.size() + resources_.size() >=
                                      mostResources) {
        return;
    }
    QNetworkReply* reply = get(url);
    waiting_[url] = reply;
    connect(reply, &QNetworkReply::finished, this,
            [this, reply, url, visit = visit_]() {
        reply->deleteLater();
        if (visit != visit_) return;
        waiting_.remove(url);
        resources_[url] = reply->error() == QNetworkReply::NoError
            ? reply->readAll() : QByteArray();
        if (!waiting_.isEmpty()) return;
        render();                       // which can ask for others
        if (waiting_.isEmpty()) complete();
    });
}

QString HtmlView::title() const {
    const QString title = documentTitle();
    if (!title.isEmpty()) return title;
    return url_.isLocalFile() ? QFileInfo(url_.toLocalFile()).fileName()
                              : url_.toString();
}

QString HtmlView::fullName() const {
    return url_.isLocalFile() ? QDir::toNativeSeparators(url_.toLocalFile())
                              : url_.toString();
}

QString HtmlView::body() const {
    const auto [start, end] = bodyOf(code_);
    return code_.mid(start, end - start).trimmed();
}

void HtmlView::replaceText(const QString& old, const QString& text) {
    if (old.isEmpty()) return;
    const auto [start, end] = bodyOf(code_);
    QString done = code_.left(start);
    for (qsizetype at = start; at < end;) {
        qsizetype tag = code_.indexOf('<', at);
        if (tag < 0 || tag > end) tag = end;
        done += code_.mid(at, tag - at).replace(old, text);
        qsizetype after = tag < end ? code_.indexOf('>', tag) + 1 : end;
        if (after <= tag || after > end) after = end;
        done += code_.mid(tag, after - tag);
        at = after;
    }
    code_ = done + code_.mid(end);
    render();
}

void HtmlView::setCode(const QString& code) {
    stopLoading();
    code_ = code;
    render();
}

// ---- AnimationView ----------------------------------------------------------

AnimationView::AnimationView(QWidget* parent) : QFrame(parent) {
    connect(&timer_, &QTimer::timeout, this, [this]() { step(); });
}

bool AnimationView::open(const QString& file) {
    close();
    bool ok = false;
    const QByteArray bytes = readFile(file, &ok);
    if (!ok) return false;
    try {
        clip_ = AviClip(bytes);
    } catch (const std::exception&) {
        return false;
    }
    transparent_ = clip_.frame(0).pixel(0, 0);
    return play(0, -1, -1);
}

bool AnimationView::play(int first, int last, int times) {
    if (!clip_.count()) return false;
    const int end = clip_.count() - 1;
    first_ = std::clamp(first, 0, end);
    last_ = last < 0 ? end : std::clamp(last, first_, end);
    times_ = times;
    frame_ = first_;
    update();
    if (times == 0 || (first_ == last_)) timer_.stop();
    else timer_.start(clip_.period());
    return true;
}

bool AnimationView::seek(int frame) { return play(frame, frame, 1); }

bool AnimationView::stop() {
    timer_.stop();
    return clip_.count() > 0;
}

bool AnimationView::close() {
    timer_.stop();
    clip_ = AviClip();
    update();
    return true;
}

void AnimationView::step() {
    if (frame_ < last_) {
        ++frame_;
    } else if (times_ > 0 && --times_ == 0) {
        timer_.stop();                  // and the last one stays
        return;
    } else {
        frame_ = first_;
    }
    update();
}

void AnimationView::paintEvent(QPaintEvent* event) {
    QFrame::paintEvent(event);
    if (!clip_.count()) return;
    QImage image =
        clip_.frame(frame_).convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < image.height(); ++y) {
        auto* pixels = reinterpret_cast<QRgb*>(image.scanLine(y));
        std::replace(pixels, pixels + image.width(), transparent_, QRgb(0));
    }
    QPainter painter(this);
    painter.setClipRect(contentsRect());
    painter.drawImage(rect().center() - image.rect().center(), image);
}

// ---- FormPane ---------------------------------------------------------------

void FormPane::makeHtml(Control& control) {
    auto* view = new HtmlView(this);
    Control* self = &control;
    view->arrived = [this, self](const QString& event, const QString& url) {
        userEvent(*self, event, {Sexp::makeString(url.toStdString())});
    };
    control.widget = view;
}

Sexp FormPane::callHtml(Control& control, const QString& name,
                        const SexpList& arguments) {
    auto* view = static_cast<HtmlView*>(control.widget);
    auto text = [&arguments](size_t i) { return decodeText(arguments.at(i)); };
    auto form = [](const QString& text) {
        return Sexp::makeString(text.toStdString());
    };
    if (name == "getbusy") return Sexp::makeBool(view->busy());
    if (name == "getoffline") return Sexp::makeBool(view->offline);
    if (name == "getfullname") return form(view->fullName());
    if (name == "gethtmldocument") return form(view->body());
    if (name == "getlocationname") return form(view->title());
    if (name == "getlocationurl") {
        return form(view->url().toString(QUrl::FullyEncoded));
    }
    if (name == "navigate") view->navigate(text(0));
    else if (name == "goback") view->go(-1);
    else if (name == "goforward") view->go(1);
    else if (name == "refresh") view->refresh();
    else if (name == "stop") view->stopLoading();
    else if (name == "setoffline") view->offline = isTrue(arguments.at(0));
    else if (name == "replacetext") view->replaceText(text(0), text(1));
    else if (name == "updatehtmlcode") view->setCode(text(0));
    else throw std::invalid_argument("no such function");
    return Sexp::makeBool(true);
}

Sexp FormPane::callAnimation(Control& control, const QString& name,
                             const SexpList& arguments) {
    auto* view = static_cast<AnimationView*>(control.widget);
    auto number = [&arguments](size_t i) {
        return static_cast<int>(
            std::clamp(arguments.at(i).asInt(), -1LL, 1000000000LL));
    };
    bool done = false;
    if (name == "load") done = view->open(decodeText(arguments.at(0)));
    else if (name == "play") done = view->play(number(0), number(1), number(2));
    else if (name == "seek") done = view->seek(number(0));
    else if (name == "stop") done = view->stop();
    else if (name == "close") done = view->close();
    else throw std::invalid_argument("no such function");
    return done ? Sexp::makeBool(true) : Sexp::makeNil();
}

} // namespace clautolisp
