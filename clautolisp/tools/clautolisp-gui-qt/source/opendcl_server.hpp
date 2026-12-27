#pragma once
//
// The renderer's end of the OpenDCL protocol, described in
// autolisp-opendcl/documentation/wire-protocol.org: it makes the forms the
// runtime asks for and tells it what the user does with them.

#include "opendcl_form.hpp"

#include <QHash>
#include <QMap>
#include <QObject>
#include <QSharedPointer>

namespace clautolisp {

class OpenDclServer : public QObject, private FormReporter {
    Q_OBJECT
public:
    using Send = std::function<void(const Sexp&)>;
    explicit OpenDclServer(Send send, QObject* parent = nullptr);
    ~OpenDclServer() override;

    // Deal with MESSAGE and return true, or return false when it is not one of
    // this protocol.
    bool handle(const Sexp& message);

    // The visible window of the form NAME, or null.
    FormWindow* windowNamed(const QString& name) const;

private:
    struct Shown {
        QString project;
        FormPane* pane = nullptr;
        FormWindow* window = nullptr;   // null for a tab page
        bool hasPosition = false;
        QPoint position;
    };

    Send send_;
    QHash<QString, QSharedPointer<OpenDclProject>> projects_;
    QMap<long long, Shown> forms_;      // by FID, so in the order of opening
    QHash<long long, std::function<void(const Sexp&)>> asked_;
    long long lastRequest_ = 0;

    void hello();
    void openForm(const SexpList& items);
    void setPicture(const SexpList& items);
    void setProperty(const SexpList& items);
    void answer(long long number, const std::string& request,
                const SexpList& items);
    void forget(long long fid);
    // The form and the control with the focus, (FID CID), or nil.
    Sexp focus() const;
    void reply(long long number, Sexp answer);
    void refuse(long long number, const char* code, const std::string& why);
    void complain(const std::string& why);

    void event(long long fid, long long cid, const QString& name,
               SexpList arguments) override;
    void ask(long long fid, long long cid, const QString& name,
             SexpList arguments,
             std::function<void(const Sexp&)> then) override;
    void askItems(long long fid, long long cid, int row, int column,
                  std::function<void(const Sexp&)> then) override;
    void changed(long long fid, long long cid, const QString& name,
                 const Sexp& value) override;
    void closed(long long fid, int status) override;
};

} // namespace clautolisp
