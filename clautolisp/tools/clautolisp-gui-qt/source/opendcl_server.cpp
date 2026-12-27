#include "opendcl_server.hpp"
#include "opendcl_dialogs.hpp"

#include <QApplication>
#include <QPointer>

#include <stdexcept>

namespace clautolisp {

namespace {

const long long protocolVersion = 1;

Sexp keyword(const char* name) { return Sexp::makeKeyword(name); }
Sexp number(long long value) { return Sexp::makeInt(value); }
Sexp text(const QString& value) {
    return Sexp::makeString(value.toStdString());
}
Sexp list(SexpList items) { return Sexp::makeList(std::move(items)); }

Sexp positionOf(const FormWindow* window) {
    return list({number(window->x()), number(window->y())});
}

bool isInt(const Sexp& form) { return form.type() == Sexp::Type::Integer; }

} // namespace

OpenDclServer::OpenDclServer(Send send, QObject* parent)
    : QObject(parent), send_(std::move(send)) {}

OpenDclServer::~OpenDclServer() {
    for (const Shown& shown : forms_) delete shown.window;
}

bool OpenDclServer::handle(const Sexp& message) {
    const SexpList& items = message.asList();
    const std::string& tag = items[0].asKeyword();
    try {
        if (tag == "OPENDCL-HELLO") {
            hello();
        } else if (tag == "PROJECT-LOAD" && items.size() == 3) {
            projects_.insert(decodeText(items[1]),
                             QSharedPointer<OpenDclProject>::create(
                                 decodeOpenDclProject(items[2])));
        } else if (tag == "PROJECT-UNLOAD" && items.size() == 2) {
            projects_.remove(decodeText(items[1]));
        } else if (tag == "PICTURE-SET" && items.size() == 4 && isInt(items[2])) {
            setPicture(items);
        } else if (tag == "FORM-OPEN" && items.size() == 5) {
            openForm(items);
        } else if (tag == "FORM-SHOW" && items.size() == 2) {
            // closed meanwhile: nothing to do
            Shown shown = forms_.value(items[1].asInt());
            if (shown.window) {
                shown.window->present(shown.hasPosition ? &shown.position
                                                        : nullptr);
                shown.pane->reportGeometry();
            }
        } else if (tag == "PROPERTY-SET" && items.size() == 5) {
            setProperty(items);
        } else if (tag == "DRAW" && items.size() == 4) {
            Shown shown = forms_.value(items[1].asInt());
            if (shown.pane) {           // else closed meanwhile
                shown.pane->draw(items[2].asInt(), items[3].asList());
            }
        } else if (tag == "REQUEST" && items.size() >= 3 && isInt(items[1])) {
            answer(items[1].asInt(), items[2].asKeyword(), items);
        } else if (tag == "REPLY" && items.size() == 3 && isInt(items[1])) {
            auto then = asked_.take(items[1].asInt());
            const SexpList& answer = items[2].asList();
            if (then) {
                // a refusal is no answer: as if there were no handler
                bool ok = answer.size() == 2 && answer[0].asKeyword() == "OK";
                then(ok ? answer[1] : Sexp::makeNil());
            }
        } else {
            return false;
        }
    } catch (const std::exception& problem) {
        complain(problem.what());
    }
    return true;
}

void OpenDclServer::hello() {
    // There can be a while without any window, between two forms.
    QApplication::setQuitOnLastWindowClosed(false);
    SexpList shows;
    for (const char* type : {"MODAL", "MODELESS", "PALETTE", "CONTROL-BAR",
                             "TAB-PAGE", "FILE-DIALOG"}) {
        shows.push_back(keyword(type));
    }
    for (const QString& type : FormPane::controlTypes()) {
        shows.push_back(Sexp::makeKeyword(type.toStdString()));
    }
    send_(list({keyword("OPENDCL-HELLO"), number(protocolVersion),
                list(std::move(shows))}));
}

void OpenDclServer::setPicture(const SexpList& items) {
    const QString key = decodeText(items[1]);
    const long long id = items[2].asInt();
    auto project = projects_.value(key);
    if (!project) return;
    if (items[3].type() == Sexp::Type::Nil) project->pictures.remove(id);
    else project->pictures.insert(id, decodePicture(items[3]));
    for (const Shown& shown : forms_) {
        if (shown.project == key) shown.pane->setPictures(project->pictures);
    }
}

void OpenDclServer::openForm(const SexpList& items) {
    long long fid = items[1].asInt();
    QString key = decodeText(items[2]);
    auto project = projects_.value(key);
    long long index = items[3].asInt();
    if (!project || !isInt(items[3]) || index < 0 ||
        index >= project->forms.size()) {
        throw std::runtime_error("There is no such form in the project " +
                                 key.toStdString() + ".");
    }
    const OpenDclFormSpec& spec = project->forms[static_cast<int>(index)];
    Shown shown;
    shown.project = key;
    if (spec.itself.type == "TAB-PAGE") {
        // It belongs to the last form opened that has the name of its parent.
        Shown owner;
        for (const Shown& other : forms_) {
            if (other.project == key && other.pane->spec().id == spec.parent &&
                other.pane->spec().itself.type != "TAB-PAGE") {
                owner = other;
            }
        }
        if (!owner.pane) {
            throw std::runtime_error("The form of a tab page is not open.");
        }
        shown.pane = new FormPane(fid, spec, project->pictures, *this);
        owner.pane->addPage(shown.pane);
    } else {
        shown.pane = new FormPane(fid, spec, project->pictures, *this);
        shown.window = new FormWindow(shown.pane, *this);
        const SexpList& position = items[4].asList();
        if (position.size() == 2) {
            shown.hasPosition = true;
            shown.position = QPoint(static_cast<int>(position[0].asInt()),
                                    static_cast<int>(position[1].asInt()));
        }
    }
    forms_.insert(fid, shown);
}

void OpenDclServer::setProperty(const SexpList& items) {
    auto shown = forms_.constFind(items[1].asInt());
    if (shown == forms_.constEnd()) return;     // closed meanwhile
    QString name = decodeText(items[3]);
    long long cid = items[2].asInt();
    if (!shown->pane->setProperty(cid, name, items[4])) {
        throw std::runtime_error("There is no control " + std::to_string(cid) +
                                 " in the form.");
    }
    if (cid == 0 && shown->window) shown->window->applyProperty(name);
}

void OpenDclServer::answer(long long id, const std::string& request,
                           const SexpList& items) {
    if (request == "FORM-CLOSE" && items.size() == 5) {
        long long fid = items[3].asInt();
        Shown shown = forms_.value(fid);
        if (!shown.window) {
            refuse(id, "NO-SUCH-FORM",
                   "Form " + std::to_string(fid) + " is closed.");
            return;
        }
        Sexp position = positionOf(shown.window);
        if (isInt(items[4]) && items[4].asInt() == 1) shown.pane->reportFiles();
        forget(fid);
        reply(id, list({keyword("OK"), position}));
    } else if (request == "CALL" && items.size() == 7) {
        Shown shown = forms_.value(items[3].asInt());
        if (!shown.pane) {
            refuse(id, "NO-SUCH-FORM", "The form is closed.");
        } else if (!shown.pane->hasControl(items[4].asInt())) {
            refuse(id, "NO-SUCH-CONTROL", "The form has no such control.");
        } else {
            Sexp value;
            try {
                value = shown.pane->call(items[4].asInt(), decodeText(items[5]),
                                         items[6].asList());
            } catch (const std::invalid_argument&) {
                refuse(id, "UNSUPPORTED",
                       items[5].asString() + " is not possible here yet.");
                return;
            }
            reply(id, list({keyword("OK"), value}));
        }
    } else if (request == "ASK" && items.size() == 5) {
        const QString function = decodeText(items[3]);
        if (function == "GetFocus") {
            reply(id, list({keyword("OK"), focus()}));
            return;
        }
        bool known = askScreen(function, items[4].asList(),
                               [self = QPointer<OpenDclServer>(this), id](Sexp value) {
            if (self) self->reply(id, list({keyword("OK"), std::move(value)}));
        });
        if (!known) {
            refuse(id, "UNSUPPORTED",
                   items[3].asString() + " is not possible here yet.");
        }
    } else {
        refuse(id, "UNSUPPORTED", "This request is not known here.");
    }
}

void OpenDclServer::forget(long long fid) {
    Shown shown = forms_.take(fid);
    if (!shown.window) return;
    for (FormPane* page : shown.pane->pages()) forms_.remove(page->fid());
    // This can be the answer to something the window is doing.
    shown.window->hide();
    shown.window->deleteLater();
}

Sexp OpenDclServer::focus() const {
    const QWidget* widget = QApplication::focusWidget();
    const FormPane* pane = nullptr;
    for (const Shown& shown : forms_) {
        const QWidget* form = shown.window ? static_cast<QWidget*>(shown.window)
                                           : shown.pane;
        // a tab page is in the pane of its form
        if (widget && (form == widget || form->isAncestorOf(widget)) &&
            (!pane || pane->isAncestorOf(form))) {
            pane = shown.pane;
        }
    }
    if (!pane) return Sexp::makeNil();
    return list({number(pane->fid()), number(pane->controlAround(widget))});
}

FormWindow* OpenDclServer::windowNamed(const QString& name) const {
    FormWindow* found = nullptr;
    for (const Shown& shown : forms_) {
        if (shown.window && shown.window->isVisible() &&
            shown.pane->form().name.compare(name, Qt::CaseInsensitive) == 0) {
            found = shown.window;
        }
    }
    return found;
}

// ---- What is said to the runtime --------------------------------------------

void OpenDclServer::reply(long long id, Sexp answer) {
    send_(list({keyword("REPLY"), number(id), std::move(answer)}));
}

void OpenDclServer::refuse(long long id, const char* code,
                           const std::string& why) {
    reply(id, list({keyword("ERROR"), keyword(code), Sexp::makeString(why)}));
}

void OpenDclServer::complain(const std::string& why) {
    send_(list({keyword("ERROR"), Sexp::makeString(why)}));
}

void OpenDclServer::event(long long fid, long long cid, const QString& name,
                          SexpList arguments) {
    // Hiding a window takes the focus from its controls: too late to matter.
    if (!forms_.contains(fid)) return;
    send_(list({keyword("EVENT"), number(fid), number(cid), text(name),
                list(std::move(arguments))}));
}

void OpenDclServer::ask(long long fid, long long cid, const QString& name,
                        SexpList arguments,
                        std::function<void(const Sexp&)> then) {
    long long id = ++lastRequest_;
    asked_.insert(id, std::move(then));
    send_(list({keyword("REQUEST"), number(id), keyword("EVENT"), number(fid),
                number(cid), text(name), list(std::move(arguments))}));
}

void OpenDclServer::askItems(long long fid, long long cid, int row, int column,
                             std::function<void(const Sexp&)> then) {
    long long id = ++lastRequest_;
    asked_.insert(id, std::move(then));
    send_(list({keyword("REQUEST"), number(id), keyword("CELL-ITEMS"),
                number(fid), number(cid), number(row), number(column)}));
}

void OpenDclServer::changed(long long fid, long long cid, const QString& name,
                            const Sexp& value) {
    if (!forms_.contains(fid)) return;
    send_(list({keyword("PROPERTY-CHANGED"), number(fid), number(cid),
                text(name), value}));
}

void OpenDclServer::closed(long long fid, int status) {
    Shown shown = forms_.value(fid);
    if (!shown.window) return;
    Sexp position = positionOf(shown.window);
    forget(fid);
    send_(list({keyword("FORM-CLOSED"), number(fid), number(status),
                position}));
}

} // namespace clautolisp
