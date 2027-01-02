// clautolisp-gui-qt — Qt6 subprocess driver for the clautolisp DCL
// renderer. Speaks the sexp wire protocol over stdio, and that of OpenDCL
// (opendcl_server.hpp) when the runtime begins with (:opendcl-hello ...).
//
// stdin is read on a dedicated worker thread because Qt's
// QSocketNotifier is unreliable on macOS for non-socket file
// descriptors (pipes). The worker reads one complete s-expression
// per message (counting parens / handling escaped strings) and
// emits the raw bytes via a queued Qt signal. The main thread
// parses and dispatches.

#include "dialog_window.hpp"
#include "opendcl_server.hpp"
#include "player.hpp"
#include "sexp.hpp"
#include "wire.hpp"

#include <QApplication>
#include <QByteArray>
#include <QHash>
#include <QPointer>
#include <QThread>

#include <cstdio>
#include <cstdlib>
#include <iostream>
#include <memory>
#include <sstream>
#include <string>
#include <unistd.h>

#ifdef __APPLE__
#include <ApplicationServices/ApplicationServices.h>
#endif

namespace {

class StdinReader : public QThread {
    Q_OBJECT
public:
    void run() override {
        std::string buffer;
        int paren_depth = 0;
        bool in_string = false;
        bool escape_next = false;
        bool seen_form = false;
        const bool debug = std::getenv("CLAUTOLISP_GUI_DEBUG") != nullptr;
        if (debug) std::cerr << "[gui-qt] reader thread up\n";
        while (true) {
            int c = std::cin.get();
            if (c == EOF) {
                emit eof();
                return;
            }
            buffer.push_back(static_cast<char>(c));
            if (in_string) {
                if (escape_next) {
                    escape_next = false;
                } else if (c == '\\') {
                    escape_next = true;
                } else if (c == '"') {
                    in_string = false;
                }
                continue;
            }
            if (c == '"') {
                in_string = true;
                seen_form = true;
                continue;
            }
            if (c == '(') {
                paren_depth++;
                seen_form = true;
                continue;
            }
            if (c == ')') {
                paren_depth--;
                if (paren_depth == 0) {
                    if (debug) std::cerr << "[gui-qt] form: " << buffer << "\n";
                    emit messageReady(QByteArray::fromStdString(buffer));
                    buffer.clear();
                    seen_form = false;
                }
                continue;
            }
            // Whitespace at depth 0 with no form started: discard.
            if (paren_depth == 0 && !seen_form &&
                (c == ' ' || c == '\t' || c == '\n' || c == '\r')) {
                buffer.clear();
            }
        }
    }

signals:
    void messageReady(QByteArray bytes);
    void eof();
};

class Driver : public QObject {
    Q_OBJECT
public:
    // Without LISTEN the messages come from a script only.
    explicit Driver(bool listen)
        : opendcl_([](const clautolisp::Sexp& message) {
              clautolisp::writeMessage(std::cout, message);
          }) {
        if (!listen) return;
        connect(&reader_, &StdinReader::messageReady,
                this, &Driver::onMessage,
                Qt::QueuedConnection);
        connect(&reader_, &StdinReader::eof,
                qApp, &QApplication::quit,
                Qt::QueuedConnection);
        reader_.start();
    }

    ~Driver() override {
        if (reader_.isRunning()) {
            reader_.terminate();
            reader_.wait(200);
        }
    }

    void emitAction(long long id, const QString& key, const QString& value, const QString& reason) {
        clautolisp::SexpList items;
        items.push_back(clautolisp::Sexp::makeKeyword("ACTION"));
        items.push_back(clautolisp::Sexp::makeInt(id));
        items.push_back(clautolisp::Sexp::makeString(key.toStdString()));
        // an image button tells where it was picked, its $x and $y
        const QStringList at = reason == "picked" ? value.split(' ') : QStringList();
        items.push_back(clautolisp::Sexp::makeString(
            at.size() == 2 ? std::string("1") : value.toStdString()));
        items.push_back(clautolisp::Sexp::makeKeyword(
            QString("REASON-").append(at.size() == 2 ? "selected" : reason).toUpper().toStdString()));
        for (const QString& coordinate : at) {
            items.push_back(clautolisp::Sexp::makeInt(coordinate.toInt()));
        }
        clautolisp::writeMessage(std::cout,
                                  clautolisp::Sexp::makeList(std::move(items)));
    }

    void emitDone(long long id, int status) {
        clautolisp::SexpList items;
        items.push_back(clautolisp::Sexp::makeKeyword("DONE"));
        items.push_back(clautolisp::Sexp::makeInt(id));
        items.push_back(clautolisp::Sexp::makeInt(status));
        clautolisp::writeMessage(std::cout,
                                  clautolisp::Sexp::makeList(std::move(items)));
    }

private slots:
    void onMessage(QByteArray bytes) {
        std::istringstream in(bytes.toStdString());
        clautolisp::SexpReader reader(in);
        clautolisp::Sexp msg;
        try {
            if (!reader.readMessage(msg)) return;
        } catch (const std::exception& e) {
            std::cerr << "[gui-qt] sexp read error: " << e.what() << '\n';
            return;
        }
        dispatch(msg);
    }

public:
    clautolisp::OpenDclServer& opendcl() { return opendcl_; }

    void dispatch(const clautolisp::Sexp& msg) {
        if (msg.type() != clautolisp::Sexp::Type::List || msg.asList().empty()) {
            return;
        }
        const auto& items = msg.asList();
        const auto& head = items[0];
        if (head.type() != clautolisp::Sexp::Type::Keyword) return;
        if (opendcl_.handle(msg)) return;
        const std::string& tag = head.asKeyword();
        if (tag == "OPEN-DIALOG") {
            handleOpen(msg);
        } else if (tag == "CLOSE-DIALOG") {
            handleClose(msg);
        } else if (tag == "SET-TILE") {
            handleSet(msg);
        } else if (tag == "MODE-TILE") {
            handleMode(msg);
        } else if (tag == "POPULATE-LIST") {
            handlePopulateList(msg);
        } else if (tag == "IMAGE-PAINT") {
            handleImagePaint(msg);
        } else if (tag == "FOCUS") {
            // Optional: focus a key.
        } else if (tag == "BYE") {
            QApplication::quit();
        }
    }

private:
    clautolisp::OpenDclServer opendcl_;
    StdinReader reader_;
    QHash<long long, QPointer<clautolisp::DialogWindow>> windows_;

    void handleOpen(const clautolisp::Sexp& msg) {
        const auto& items = msg.asList();
        if (items.size() < 4) return;
        long long id = items[1].asInt();
        try {
            clautolisp::Tile tile = clautolisp::decodeTile(items[3]);
            auto* window = new clautolisp::DialogWindow(
                id, tile,
                [this, id](const QString& k, const QString& v, const QString& r) {
                    emitAction(id, k, v, r);
                },
                [this, id](int status) {
                    emitDone(id, status);
                });
            // a dialog opened by an action of another one: that one waits
            for (const auto& other : windows_) {
                if (other) window->setWindowModality(Qt::ApplicationModal);
            }
            windows_.insert(id, window);
            window->show();
            window->raise();
            window->activateWindow();
        } catch (const std::exception& e) {
            std::cerr << "[gui-qt] decode error: " << e.what() << '\n';
        }
    }

    void handleClose(const clautolisp::Sexp& msg) {
        const auto& items = msg.asList();
        if (items.size() < 2) return;
        long long id = items[1].asInt();
        if (auto window = windows_.take(id)) window->close();
    }

    void handleSet(const clautolisp::Sexp& msg) {
        const auto& items = msg.asList();
        if (items.size() < 4) return;
        long long id = items[1].asInt();
        if (auto window = windows_.value(id)) {
            window->setTileValue(clautolisp::sexpToQString(items[2]),
                                  clautolisp::sexpToQString(items[3]));
        }
    }

    void handleMode(const clautolisp::Sexp& msg) {
        const auto& items = msg.asList();
        if (items.size() < 4) return;
        long long id = items[1].asInt();
        if (auto window = windows_.value(id)) {
            window->setTileMode(clautolisp::sexpToQString(items[2]),
                                 static_cast<int>(items[3].asInt()));
        }
    }

    void handleImagePaint(const clautolisp::Sexp& msg) {
        // (:image-paint DID KEY (PRIM1 PRIM2 ...))
        const auto& items = msg.asList();
        if (items.size() < 4) return;
        long long id = items[1].asInt();
        QString key = clautolisp::sexpToQString(items[2]);
        clautolisp::SexpList prims;
        if (items[3].type() == clautolisp::Sexp::Type::List) {
            prims = items[3].asList();
        }
        if (auto window = windows_.value(id)) {
            window->paintImage(key, prims);
        }
    }

    void handlePopulateList(const clautolisp::Sexp& msg) {
        // (:populate-list DID KEY OPERATION INDEX (ITEM1 ITEM2 ...))
        const auto& items = msg.asList();
        if (items.size() < 6) return;
        long long id = items[1].asInt();
        QString key = clautolisp::sexpToQString(items[2]);
        int operation = static_cast<int>(items[3].asInt());
        int index = static_cast<int>(items[4].asInt());
        QStringList strings;
        if (items[5].type() == clautolisp::Sexp::Type::List) {
            for (const auto& item : items[5].asList()) {
                strings << clautolisp::sexpToQString(item);
            }
        }
        if (auto window = windows_.value(id)) {
            window->populateList(key, operation, index, strings);
        }
    }
};

} // namespace

#include "main.moc"

int main(int argc, char** argv) {
    // Decouple C++ streams from C stdio so the reader thread's
    // std::cin.get() does not contend with the buffer state of any
    // other reader. Unbuffer cout so the runtime sees our action /
    // done messages immediately, not after the next newline batch.
    std::ios_base::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::cout.setf(std::ios::unitbuf);
    std::setvbuf(stdout, nullptr, _IONBF, 0);

#ifdef __APPLE__
    // When launched from a parent process that inherits only pipes
    // (no controlling TTY, no .app bundle), macOS marks us as a
    // background process and the WindowServer refuses to create
    // visible windows. Promote ourselves to a foreground app so
    // dialogs from clautolisp's subprocess actually appear.
    {
        ProcessSerialNumber psn = { 0, kCurrentProcess };
        TransformProcessType(&psn, kProcessTransformToForegroundApplication);
    }
#endif

    QApplication app(argc, argv);

    // --demo: pop a built-in dialog and exit. Useful for verifying
    // that Qt itself is healthy before debugging the wire protocol.
    for (int i = 1; i < argc; ++i) {
        if (std::string(argv[i]) == "--demo") {
            clautolisp::Tile root;
            root.type = "DIALOG";
            root.attributes["label"] = "clautolisp-gui-qt smoke test";
            clautolisp::Tile text;
            text.type = "TEXT";
            text.attributes["label"] = "If you can see this, Qt is wired up.";
            root.children.append(text);
            clautolisp::Tile ok;
            ok.type = "OK-ONLY";
            root.children.append(ok);
            clautolisp::DialogWindow window(0, root,
                [](const QString&, const QString&, const QString&) {},
                [](int) { QApplication::quit(); });
            window.show();
            window.raise();
            window.activateWindow();
            return app.exec();
        }
    }

    // --replay FILE: the messages of FILE instead of those of the runtime.
    // --act FILE: do what FILE says with the forms the runtime shows.
    // Both are for tests; player.hpp says what the files can contain.
    std::string script;
    bool replay = false;
    for (int i = 1; i < argc; ++i) {
        std::string option(argv[i]);
        if (option == "--replay" || option == "--act") {
            if (i + 1 >= argc) {
                std::cerr << "clautolisp-gui-qt: " << option
                          << " needs a file\n";
                return 2;
            }
            script = argv[++i];
            replay = option == "--replay";
        }
    }

    Driver driver(!replay);
    std::unique_ptr<clautolisp::Player> player;
    if (!script.empty()) {
        try {
            player = std::make_unique<clautolisp::Player>(
                script, driver.opendcl(),
                [&driver](const clautolisp::Sexp& message) {
                    driver.dispatch(message);
                },
                replay);
        } catch (const std::exception& problem) {
            std::cerr << "clautolisp-gui-qt: " << problem.what() << '\n';
            // The reader thread waits for its input: see below.
            std::_Exit(2);
        }
    }
    int code = app.exec();

    // The reader thread is parked in std::cin.get(); QThread's
    // destructor will qFatal if the thread is still running when
    // ~StdinReader fires. Close stdin to wake it up, give it a beat
    // to wind down, then _exit() — we're tearing down the process
    // anyway and don't need Qt's static destructors.
    ::close(STDIN_FILENO);
    QThread::msleep(50);
    std::_Exit(code);
}
