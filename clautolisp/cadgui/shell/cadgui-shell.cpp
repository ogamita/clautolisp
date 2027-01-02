// cadgui-shell -- the embedded-ECL Qt6 shell of the cadgui host.
// cadgui-2-qt6-gui-host.issue slices A/C/D/E + the MULTI-THREADED live window.
//
// The shell is the host PROCESS: it boots embedded ECL, loads clautolisp/cadgui
// (which pulls cador), and is an interactive CAD canvas on the cador model.
//   CL owns the model; C++ owns the window + per-frame paint + pan/zoom + input.
//   The boundary (the cadgui protocol) crosses only on regen and on input.
//
// THREADING (the "right architecture", cadgui-2 "Threading architecture"):
//   Qt's event loop and ALL QWidget work run on the MAIN thread. The application
//   lisp runs on a NEW ECL thread (mp:process-run-function) -- it is the single
//   actor that touches the cador model: it evaluates commands AND exports the
//   display list, both on its own thread, so there is no cross-thread CL race
//   and no cador-wide lock. The main thread only ever reads a C++ SNAPSHOT
//   (std::mutex-guarded) to paint, and hands the runner work across two
//   thread-safe queues:
//     - CommandQueue: the command line posts strings; the runner evaluates them.
//     - PointQueue:   a click posts a world point; the runner's blocked
//                     getpoint/entsel (via *cadgui-input-hook*) consumes it.
//   After each command the runner exports a fresh snapshot and asks the main
//   thread to repaint, cross-thread, via QMetaObject::invokeMethod(Queued).
//   This is the single-document shape of cador's park-by-threads model; the
//   multi-document scheduler (per-document runner/driver pairs) layers on top.
//
// Modes:
//   (default)        a LIVE window: real mouse drives getpoint/entsel, wheel
//                    zooms, middle-drag pans, 'e' zoom-extents, a command line
//                    at the bottom evals AutoLISP; QApplication::exec(). The app
//                    lisp runs on its own thread.
//   --render FILE    render the current scene offscreen to FILE and exit (CI);
//                    static, no runner thread.
//   --demo FILE      offscreen, threaded: start the runner, post a getpoint-
//                    driven command, feed SYNTHETIC device clicks through the
//                    REAL handler (device->world->PointQueue) when the runner is
//                    awaiting, wait for the published snapshot, save FILE. The
//                    headless validation of the multi-threaded live path.

#ifdef _WIN32
// This ECL is built with native Win32 threads (ECL_WINDOWS_THREADS), so ecl.h
// hard-typedefs pthread_t / pthread_mutex_t / pthread_cond_t as HANDLE. That
// clashes with winpthread's <pthread.h>, which Qt's libstdc++ pulls in. Rename
// ECL's copies while ecl.h is processed -- ECL only uses them for its own
// internal mp structs, which this shell never touches -- so both can coexist.
// Also stop windows.h (pulled in by ecl.h) from defining the min/max macros
// that would break Qt's headers.
#  ifndef NOMINMAX
#    define NOMINMAX 1
#  endif
#  define pthread_t       ecl_win_pthread_t
#  define pthread_mutex_t ecl_win_pthread_mutex_t
#  define pthread_cond_t  ecl_win_pthread_cond_t
#  include <ecl/ecl.h>
#  undef pthread_t
#  undef pthread_mutex_t
#  undef pthread_cond_t
#else
#  include <ecl/ecl.h>
#endif

// When built with -DCADGUI_USE_LIB, the whole clautolisp/cadgui closure is
// linked in as a monolithic static library (build-cadgui-lib.sh) and
// initialized from C via ecl_init_module -- no ASDF/Quicklisp at runtime, so no
// warm-cache planner overflow and no ~96 s recompile. The generated header
// declares the (randomised) init symbol as CADGUI_LIB_INIT. See NOTES-ecl.md.
#ifdef CADGUI_USE_LIB
#  include "cadgui-lib-init.h"
#endif

#include <QtWidgets/QApplication>
#include <QtWidgets/QWidget>
#include <QtWidgets/QLineEdit>
#include <QtWidgets/QLabel>
#include <QtWidgets/QVBoxLayout>
#include <QtWidgets/QPlainTextEdit>
#include <QtWidgets/QMessageBox>
#include <QtWidgets/QFileDialog>
#include <QtWidgets/QPushButton>
#include <QtWidgets/QMenuBar>
#include <QtWidgets/QMenu>
#include <QtWidgets/QToolBar>
#include <QtWidgets/QDialog>
#include <QtWidgets/QFormLayout>
#include <QtWidgets/QDialogButtonBox>
#include <QtWidgets/QScrollBar>
#include <QtGui/QAction>
#include <QtGui/QShortcut>
#include <QtGui/QKeySequence>
#include <QtGui/QPainter>
#include <QtGui/QPainterPath>
#include <QtCore/QStringList>
#include <QtGui/QFontMetrics>
#include <QtGui/QPixmap>
#include <QtGui/QColor>
#include <QtGui/QMouseEvent>
#include <QtGui/QWheelEvent>
#include <QtGui/QKeyEvent>
#include <QtCore/QEvent>
#include <QtGui/QTextCursor>
#include <QtCore/QString>
#include <QtCore/QPointF>
#include <QtCore/QTimer>
#include <QtCore/QMetaObject>

#include <vector>
#include <deque>
#include <string>
#include <mutex>
#include <condition_variable>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <climits>
#include <csignal>
#include <unistd.h>
#ifndef _WIN32
#include <pthread.h>        // pthread_sigmask (POSIX terminal-SIGINT handler)
#endif

// ---- embedded-ECL helpers ------------------------------------------------
static cl_object eval_str(const char *code) {
    return cl_safe_eval(c_string_to_object(code), ECL_NIL, ECL_NIL);
}
static std::string lisp_string(cl_object s) {
    if (ECL_STRINGP(s)) {
        cl_object b = si_coerce_to_base_string(s);
        return std::string((const char *)b->base_string.self, b->base_string.fillp);
    }
    return std::string();
}
static cl_object to_base_string(const std::string &s) {
    return ecl_make_simple_base_string(s.c_str(), (cl_index)s.size());
}

// ---- a thread-safe blocking queue (runner blocks in take, main does put) ---
template <class T>
class BlockingQueue {
public:
    void put(T v) {
        { std::lock_guard<std::mutex> g(m_); q_.push_back(std::move(v)); }
        cv_.notify_one();
    }
    T take() {                                   // blocks the calling thread
        std::unique_lock<std::mutex> l(m_);
        cv_.wait(l, [this] { return !q_.empty(); });
        T v = std::move(q_.front()); q_.pop_front();
        return v;
    }
private:
    std::deque<T> q_;
    std::mutex m_;
    std::condition_variable cv_;
};

// ---- the cador display-list model, marshalled to C++ ----------------------
// text-hatch-rendering: one formatted run of an MTEXT line (see %scene-mtext-spans).
struct MSpan {
    std::string text;                  // run text (UTF-8); "" for a stacked fraction
    double hfac = 1, wfac = 1, obl = 0;// height factor (x entity height), width factor, oblique deg
    int aci = -1;                      // colour index, or -1 => inherit the entity colour
    int flags = 0;                     // 1 underline 2 overline 4 strike 8 bold 16 italic
    std::string kind = "run";          // "run" | "stack"
    std::string num, den;              // stacked-fraction numerator / denominator
    int bar = 0;                       // stack separator: 0 none (^) 1 bar (/) 2 diagonal (#)
};
struct Prim {
    std::string kind = "POLYLINE";     // POLYLINE (default) or TEXT
    std::string handle, layer;
    long aci = 256; bool closed = false;
    std::vector<double> pts;
    // slice 3g resolved paint style (appended to the display primitive):
    int r = -1, g = -1, b = -1;        // resolved RGB 0..255, or -1 => use aci_to_rgb
    double lineweight = -1;            // 1/100 mm, or -1 => default pen width
    std::vector<double> dashes;        // world-unit dash/gap lengths, empty => solid
    // text-hatch-rendering: single-line TEXT glyph fields (kind == "TEXT"). PTS
    // above is then the ink box (pick/hover/extents); these drive the glyphs.
    std::string text;                  // the string (UTF-8)
    double tx = 0, ty = 0;             // baseline anchor (world)
    double theight = 1;                // text height (world units)
    double trot = 0;                   // rotation, degrees CCW
    double tobl = 0;                   // oblique angle, degrees
    double twf = 1;                    // width factor
    int halign = 0, valign = 0;        // DXF 72 (0 L/1 C/2 R/3 A/4 M/5 F), 73 (0 base/1 bot/2 mid/3 top)
    // text-hatch-rendering: MTEXT paragraph (kind == "MTEXT"); tx/ty = insertion,
    // theight = char height, trot = rotation. Lines are \P-split and code-stripped.
    double trefw = 0;                   // MTEXT reference width (world; 0 = unset)
    double tspacing = 1;               // MTEXT line-spacing factor (DXF 44)
    int tattach = 1;                   // MTEXT attachment point (DXF 71, 1-9)
    std::vector<std::vector<MSpan>> tspans;  // MTEXT paragraph lines, each a run of spans
    // text-hatch-rendering: SOLID hatch boundary loops (kind == "FILL"), each a flat
    // (x0 y0 x1 y1 ...) chain; the shell fills them even-odd so inner loops are islands.
    std::vector<std::vector<double>> loops;
};
// pull_* call into Lisp -- they run ONLY on the runner thread (or on the main
// thread BEFORE the runner starts, when there is no concurrency).
static std::vector<Prim> pull_prims(const char *form) {
    std::vector<Prim> prims;
    cl_object dl = eval_str(form);
    for (cl_object p = dl; p != ECL_NIL; p = ecl_cdr(p)) {
        cl_object prim = ecl_car(p);
        cl_object rest = ecl_cdr(prim);
        Prim out;
        out.kind = lisp_string(cl_symbol_name(ecl_car(prim)));   // POLYLINE | TEXT
        out.handle = lisp_string(ecl_car(rest)); rest = ecl_cdr(rest);
        out.layer  = lisp_string(ecl_car(rest)); rest = ecl_cdr(rest);
        out.aci    = ecl_to_fixnum(ecl_car(rest)); rest = ecl_cdr(rest);
        out.closed = (ecl_car(rest) != ECL_NIL); rest = ecl_cdr(rest);
        for (cl_object q = ecl_car(rest); q != ECL_NIL; q = ecl_cdr(q))
            out.pts.push_back(ecl_to_double(ecl_car(q)));
        rest = ecl_cdr(rest);                           // past the coordinate list
        if (rest != ECL_NIL) {                          // RGB: (r g b) or NIL
            cl_object rgb = ecl_car(rest); rest = ecl_cdr(rest);
            if (rgb != ECL_NIL) {
                out.r = (int) ecl_to_fixnum(ecl_car(rgb));
                out.g = (int) ecl_to_fixnum(ecl_car(ecl_cdr(rgb)));
                out.b = (int) ecl_to_fixnum(ecl_car(ecl_cdr(ecl_cdr(rgb))));
            }
        }
        if (rest != ECL_NIL) {                          // lineweight (1/100 mm) or -1
            out.lineweight = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
        }
        if (rest != ECL_NIL) {                          // dashes: world-unit lengths or NIL
            for (cl_object d = ecl_car(rest); d != ECL_NIL; d = ecl_cdr(d))
                out.dashes.push_back(ecl_to_double(ecl_car(d)));
            rest = ecl_cdr(rest);                       // advance so TEXT fields can follow
        }
        if (out.kind == "TEXT" && rest != ECL_NIL) {    // single-line TEXT glyph fields
            out.tx      = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.ty      = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.theight = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.trot    = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.tobl    = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.twf     = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.halign  = (int) ecl_to_fixnum(ecl_car(rest)); rest = ecl_cdr(rest);
            out.valign  = (int) ecl_to_fixnum(ecl_car(rest)); rest = ecl_cdr(rest);
            out.text    = lisp_string(ecl_car(rest)); rest = ecl_cdr(rest);
        }
        if (out.kind == "MTEXT" && rest != ECL_NIL) {   // MTEXT paragraph
            out.tx      = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.ty      = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.theight = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.trot    = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.trefw   = ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            out.tattach = (int) ecl_to_fixnum(ecl_car(rest)); rest = ecl_cdr(rest);
            out.tspacing= ecl_to_double(ecl_car(rest)); rest = ecl_cdr(rest);
            for (cl_object L = ecl_car(rest); L != ECL_NIL; L = ecl_cdr(L)) {
                std::vector<MSpan> line;
                for (cl_object S = ecl_car(L); S != ECL_NIL; S = ecl_cdr(S)) {
                    cl_object sp = ecl_car(S);
                    MSpan ms;
                    ms.text  = lisp_string(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.hfac  = ecl_to_double(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.wfac  = ecl_to_double(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.obl   = ecl_to_double(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.aci   = (int) ecl_to_fixnum(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.flags = (int) ecl_to_fixnum(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.kind  = lisp_string(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.num   = lisp_string(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.den   = lisp_string(ecl_car(sp)); sp = ecl_cdr(sp);
                    ms.bar   = (int) ecl_to_fixnum(ecl_car(sp));
                    line.push_back(ms);
                }
                out.tspans.push_back(line);
            }
            rest = ecl_cdr(rest);
        }
        if (out.kind == "FILL" && rest != ECL_NIL) {    // SOLID hatch boundary loops
            for (cl_object L = ecl_car(rest); L != ECL_NIL; L = ecl_cdr(L)) {
                std::vector<double> loop;
                for (cl_object q = ecl_car(L); q != ECL_NIL; q = ecl_cdr(q))
                    loop.push_back(ecl_to_double(ecl_car(q)));
                out.loops.push_back(loop);
            }
            rest = ecl_cdr(rest);
        }
        prims.push_back(out);
    }
    return prims;
}
static std::vector<Prim> pull_display_list() {
    return pull_prims("(clautolisp.cadgui:cadgui-display-list)");
}
static std::vector<Prim> pull_selection() {     // the entsel-highlighted entity
    return pull_prims("(clautolisp.cadgui:cadgui-selection-geometry)");
}
static bool pull_extents(double &x0, double &y0, double &x1, double &y1) {
    cl_object e = eval_str("(clautolisp.cadgui:cadgui-extents)");
    if (e == ECL_NIL) return false;
    x0 = ecl_to_double(ecl_car(e));
    y0 = ecl_to_double(ecl_car(ecl_cdr(e)));
    x1 = ecl_to_double(ecl_car(ecl_cdr(ecl_cdr(e))));
    y1 = ecl_to_double(ecl_car(ecl_cdr(ecl_cdr(ecl_cdr(e)))));
    return true;
}
static QColor aci_to_rgb(long aci) {
    switch (aci) {
        case 1: return QColor(255, 80, 80);  case 2: return QColor(255, 255, 90);
        case 3: return QColor(110, 230, 120); case 4: return QColor(100, 220, 230);
        case 5: return QColor(120, 160, 255); case 6: return QColor(230, 120, 230);
        case 7: return QColor(235, 235, 235); default: return QColor(200, 210, 220);
    }
}
// slice 3g: the QPen for a scene primitive -- resolved truecolor/ACI colour,
// lineweight (1/100 mm) at a FIXED screen scale (zoom-independent, as the
// vendors render model-space lineweights), and a linetype dash pattern whose
// world-unit lengths are converted to device pixels via PIXELS-PER-WORLD. When
// the dashes shrink below a few pixels (zoomed far out) the line is drawn solid
// rather than as an unreadable shimmer.
static QPen pen_for_prim(const Prim &pr, double pixelsPerWorld) {
    static const double PX_PER_MM = 4.0;
    QColor col = (pr.r >= 0) ? QColor(pr.r, pr.g, pr.b) : aci_to_rgb(pr.aci);
    double w = (pr.lineweight > 0.0) ? (pr.lineweight / 100.0 * PX_PER_MM) : 1.8;
    if (w < 0.5) w = 0.5;
    QPen pen(col); pen.setWidthF(w);
    if (!pr.dashes.empty()) {
        double devTotal = 0.0;
        for (double d : pr.dashes) devTotal += d * pixelsPerWorld;
        if (devTotal >= 3.0) {                       // legible at this zoom
            double unit = (w > 0.0 ? w : 1.0);
            QVector<qreal> pat;
            for (double d : pr.dashes)
                pat.push_back(std::max(0.1, d * pixelsPerWorld / unit));
            if (pat.size() % 2) pat.push_back(pat.last());   // Qt needs an even count
            pen.setDashPattern(pat);
        }
    }
    return pen;
}

// text-hatch-rendering: paint a single-line TEXT primitive as TTF glyphs, the
// pragmatic first step (QFont / QPainter::drawText on a painter transformed to the
// baseline anchor). The font pixel size is chosen so the glyph CAP HEIGHT matches
// the CAD text height (group 40) in device pixels; the DXF 72/73 justification
// offsets the drawn string, the width factor stretches it horizontally and the
// oblique angle shears it. SHX stroke fonts and MTEXT paragraph layout are the
// heavier follow-ons (deferred-cadgui-text-hatch-rendering). ANCHORDEV is the
// baseline anchor already mapped to device coordinates.
static void draw_text_prim(QPainter &g, const Prim &pr, QPointF anchorDev,
                           double pixelsPerWorld) {
    if (pr.text.empty() || pr.theight <= 0.0) return;
    const double PI = 3.14159265358979323846;
    double px = pr.theight * pixelsPerWorld;          // CAD height in device pixels
    if (px < 3.0) return;                              // too small to read at this zoom
    QColor col = (pr.r >= 0) ? QColor(pr.r, pr.g, pr.b) : aci_to_rgb(pr.aci);
    QFont f = g.font();
    f.setPixelSize(std::max(3, (int) std::lround(px)));
    {   // match the glyph cap height to the CAD height (QFont pixel size is the em)
        QFontMetricsF m0(f);
        double cap = m0.capHeight();
        if (cap > 0.5) f.setPixelSize(std::max(3, (int) std::lround(px * px / cap)));
    }
    QFontMetricsF fm(f);
    QString s = QString::fromUtf8(pr.text.c_str());
    double adv = fm.horizontalAdvance(s);
    double dx = (pr.halign == 1) ? -adv / 2.0                       // centre
              : (pr.halign == 2 || pr.halign == 5) ? -adv : 0.0;    // right / fit
    double dy = 0.0;                                                // 0 = baseline
    if (pr.valign == 1)      dy = -fm.descent();                    // bottom
    else if (pr.valign == 2) dy = (fm.ascent() - fm.descent()) / 2; // middle
    else if (pr.valign == 3) dy = fm.ascent();                      // top
    g.save();
    g.translate(anchorDev);
    g.rotate(-pr.trot);                               // world CCW -> device (Y-down)
    if (pr.twf != 1.0) g.scale(pr.twf, 1.0);
    if (pr.tobl != 0.0) g.shear(-std::tan(pr.tobl * PI / 180.0), 0.0);
    g.setPen(col);
    g.setFont(f);
    g.drawText(QPointF(dx, dy), s);
    g.restore();
}

// ---- grips (cadgui-interactive-ux-pass1 B3) -------------------------------
// A grip of the current pick: a ROLE (VERTEX / MOVE / RADIUS, from cador's
// entity-grip-points) and its world position. The window draws a small handle at
// each -- a square for VERTEX / MOVE, a diamond for RADIUS -- so a selected entity
// shows its grips (the read side of CLAL-GRIPEDIT / :grip-stretch).
struct Grip { std::string role; double x = 0, y = 0; };
static std::vector<Grip> pull_grips(const char *form) {
    std::vector<Grip> grips;
    cl_object gl = eval_str(form);
    for (cl_object p = gl; p != ECL_NIL; p = ecl_cdr(p)) {
        cl_object g = ecl_car(p);
        Grip out;
        out.role = lisp_string(cl_symbol_name(ecl_car(g)));
        out.x = ecl_to_double(ecl_car(ecl_cdr(g)));
        out.y = ecl_to_double(ecl_car(ecl_cdr(ecl_cdr(g))));
        grips.push_back(out);
    }
    return grips;
}

// ---- the SNAPSHOT: the runner publishes it, the main thread paints it ------
struct Snapshot {
    std::vector<Prim> prims;
    std::vector<Prim> selected;              // entsel-highlighted geometry, overdrawn
    std::vector<Grip> grips;                 // the selection's grips, drawn as handles (B3)
    double x0 = 0, y0 = 0, x1 = 0, y1 = 0;
    bool haveExtents = false;
};
static std::mutex  g_snapMutex;
static Snapshot    g_snap;
static void     storeSnapshot(Snapshot s) { std::lock_guard<std::mutex> g(g_snapMutex); g_snap = std::move(s); }
static Snapshot loadSnapshot()            { std::lock_guard<std::mutex> g(g_snapMutex); return g_snap; }
static Snapshot buildSnapshot() {          // calls Lisp -> runner thread only
    Snapshot s;
    s.prims = pull_display_list();
    s.selected = pull_selection();
    s.grips = pull_grips("(clautolisp.cadgui:cadgui-grip-points)");
    s.haveExtents = pull_extents(s.x0, s.y0, s.x1, s.y1);
    return s;
}

// ---- the draw preview / ghost (cadgui-interactive-ux-pass1 B1) -------------
// While a draw command reads its next point, it publishes the PENDING element to
// the AutoLISP global *cadgui-preview* (see cadgui-preview, protocol.lisp). The
// shell PULLS it once when the read blocks -- on the CL-owning thread, in the
// draw form's live context (the same re-entrant eval the input await already
// does) -- then, on each mouse-move, paints a ghost that follows the cursor.
// Kinds: SEGMENT (a rubber line from the anchor), POLYLINE (the committed chain
// plus a rubber segment to the cursor), CIRCLE (a ghost circle whose radius is
// the centre->cursor distance), ELLIPSE (a ghost ellipse on the fixed axis, the
// other semi-axis = midpoint->cursor distance).
struct PreviewSpec {
    std::string kind;                     // "" (none), SEGMENT, POLYLINE, CIRCLE, ELLIPSE
    std::vector<QPointF> pts;             // the committed WORLD points so far
};
// Turn a (KIND (X0 Y0) ...) preview s-expr into a PreviewSpec.
static PreviewSpec parse_preview_spec(cl_object spec) {
    PreviewSpec pv;
    if (spec == ECL_NIL) return pv;
    pv.kind = lisp_string(cl_symbol_name(ecl_car(spec)));
    for (cl_object q = ecl_cdr(spec); q != ECL_NIL; q = ecl_cdr(q)) {
        cl_object pt = ecl_car(q);
        pv.pts.push_back(QPointF(ecl_to_double(ecl_car(pt)),
                                 ecl_to_double(ecl_car(ecl_cdr(pt)))));
    }
    return pv;
}
// MUST be called on a CL-owning thread inside the draw form's context.
// Single-document shell: reads *cadgui-preview* in the default context.
static PreviewSpec pull_preview() {
    return parse_preview_spec(eval_str("(clautolisp.cadgui:cadgui-preview)"));
}
// MDI: read document IDX's *cadgui-preview* in ITS OWN namespace. The draw
// form set the global in the document's namespace, but the driver thread's
// default context is not a document's, so pull_preview() read it unbound and
// the ghost never showed -- cadgui-doc-preview resolves it in DOC's context.
static PreviewSpec pull_doc_preview(int idx) {
    char form[96];
    std::snprintf(form, sizeof form,
                  "(clautolisp.cadgui:cadgui-doc-preview (aref *mdi-docs* %d))", idx);
    return parse_preview_spec(eval_str(form));
}
static std::mutex   g_previewMutex;
static PreviewSpec  g_preview;                        // single-document shell
static void     storePreview(PreviewSpec p) { std::lock_guard<std::mutex> g(g_previewMutex); g_preview = std::move(p); }
static PreviewSpec loadPreview()             { std::lock_guard<std::mutex> g(g_previewMutex); return g_preview; }
// Per-document previews for the MDI shell (indexed like g_docAwait et al.).
static std::mutex   g_docPreviewMutex;
static PreviewSpec  g_docPreview[16];
static void     storeDocPreview(int i, PreviewSpec p) { if (i<0||i>=16) return; std::lock_guard<std::mutex> g(g_docPreviewMutex); g_docPreview[i] = std::move(p); }
static PreviewSpec loadDocPreview(int i)              { std::lock_guard<std::mutex> g(g_docPreviewMutex); return (i<0||i>=16) ? PreviewSpec() : g_docPreview[i]; }

// ---- the cross-thread channels --------------------------------------------
struct Cmd { bool quit = false; std::string text; };
static BlockingQueue<QPointF> g_pointQueue;      // click -> runner's getpoint
static BlockingQueue<std::string> g_lineQueue;   // selection gesture discriminator ("."/"W"/"C"/"") -> runner's getstring
static BlockingQueue<Cmd>     g_cmdQueue;        // command line -> runner
static std::atomic<bool>      g_awaiting{false}; // runner is blocked in a get-family read
static std::atomic<bool>      g_selecting{false};// the pending read is the object-selection discriminator (:string): the
                                                 // canvas feeds a GESTURE (a click picks one; a drag-box window/crossing
                                                 // -selects many; Enter/Escape ends the selection) instead of a plain point
static std::atomic<int>       g_pointRequests{0};// total getpoint/entsel requests so far
static QWidget               *g_canvas = nullptr;

// A canvas key (Enter/Escape) answers a pending getpoint with an EMPTY line, so an
// interactive VARIABLE-point command (the :draw-lines chain) terminates. A NaN
// point on g_pointQueue is that cancel sentinel; cadgui_shell_await_input turns it
// into "" -- and parse-coordinate-list of "" is nil, so getpoint returns nil and
// the command's getpoint loop ends (without ending the command loop itself).
static QPointF cancel_point() { return QPointF(NAN, NAN); }
static bool    is_cancel_point(const QPointF &p) { return std::isnan(p.x()) || std::isnan(p.y()); }

// A polygon/fence lasso is a "WP"/"CP"/"F" discriminator then the clicked vertex
// points, closed by an empty line (getpoint -> nil ends the vertex loop). For a
// polygon the drag direction chooses window vs crossing exactly as the box does:
// a CLOCKWISE outline is a window polygon ("WP", wholly inside), a COUNTER-
// CLOCKWISE one a crossing polygon ("CP", inside or touching) -- the modern
// AutoCAD lasso convention. The vertices are world points (y up), so a negative
// signed area is clockwise.
static bool lasso_is_clockwise(const QVector<QPointF> &p) {
    double a = 0;
    for (int i = 0; i < p.size(); ++i) {
        const QPointF &u = p[i], &v = p[(i + 1) % p.size()];
        a += u.x() * v.y() - v.x() * u.y();
    }
    return a < 0;
}
// The lasso mode token for a finished gesture: "F" for a fence (open polyline),
// else "WP"/"CP" by outline direction.
static const char *lasso_mode(const QVector<QPointF> &p, bool fence) {
    return fence ? "F" : (lasso_is_clockwise(p) ? "WP" : "CP");
}

// ---- the single sanctioned route: cadgui-invoke-action --------------------
// Every MODEL-MUTATING entry point in the single-document shell -- the command
// line and the menu bar -- dispatches through clautolisp.cadgui:cadgui-invoke-action,
// never a direct eval. The driveability guard enforces the other half of the
// invariant on the Lisp side: each declared GUI binding must name a registered
// action. The shell posts the invoke FORM to its runner thread (which owns the
// Lisp model); the runner reads-and-evaluates it. A queued string is therefore
// ALWAYS a cadgui-invoke-action call -- see install_runner_hooks.
//   lisp_string_literal wraps a std::string as a Lisp string literal (escaping
//   the two reader-significant characters, " and \), so arbitrary command text
//   survives the trip as the :eval-command action's string argument.
static std::string lisp_string_literal(const std::string &s) {
    std::string out = "\"";
    for (char c : s) { if (c == '"' || c == '\\') out.push_back('\\'); out.push_back(c); }
    out.push_back('"');
    return out;
}
// Post an action with no string argument, e.g. :new-drawing / :draw-line.
static void post_action(const char *keyword) {
    g_cmdQueue.put(Cmd{false, std::string("(clautolisp.cadgui:cadgui-invoke-action ")
                               + keyword + ")"});
}
// Post the :eval-command action carrying AUTOLISP text (the command line, and
// the --demo harness). The text runs through AutoLISP inside the action's fn.
static void post_eval_command(const std::string &autolisp) {
    g_cmdQueue.put(Cmd{false,
        "(clautolisp.cadgui:cadgui-invoke-action :eval-command "
        + lisp_string_literal(autolisp) + ")"});
}

// ---- the trace console (live --mdi) ---------------------------------------
// A window that mirrors every traced action/command/message, so a tester (or an
// agent looking at the screen) can see what the engine is doing without reading
// the terminal. gui_log is thread-safe: it writes stderr and, if the console
// exists, queues an append onto the Qt main thread. cadgui-gui-log exposes it to
// the Lisp side (the driver loop and per-document hooks log through it).
static QPlainTextEdit *g_console = nullptr;

// Append TEXT to the trace console FOLLOWING THE TAIL only while the view is at
// the bottom (MINOR 2 of cadgui-entsel-pickbox-and-selection-polish). The old
// code either appended (which could jump) or moveCursor(End) (which always
// jumped via ensureCursorVisible), so once the user scrolled up to read, it
// either fought them or never came back. Now: record whether the scrollbar is
// at the bottom BEFORE inserting; insert through a DETACHED cursor so the
// visible viewport does not move on its own; then stick to the bottom only if
// we were there (so following resumes the moment the user scrolls back down)
// and otherwise hold the previous position. Must run on the Qt main thread.
// AS-PARAGRAPH mirrors appendPlainText (a new block per call, as gui_log wants);
// otherwise TEXT is inserted verbatim with its own newlines (console_append).
static void console_follow_append(const QString &text, bool as_paragraph) {
    if (!g_console) return;
    QScrollBar *sb = g_console->verticalScrollBar();
    const bool at_bottom = !sb || sb->value() >= sb->maximum() - 2;
    const int  prev      = sb ? sb->value() : 0;
    QTextCursor c(g_console->document());
    c.movePosition(QTextCursor::End);
    if (as_paragraph && !g_console->document()->isEmpty())
        c.insertBlock();
    c.insertText(text);
    if (sb) sb->setValue(at_bottom ? sb->maximum() : prev);
}

static void gui_log(const std::string &msg) {
    std::fprintf(stderr, "[cadgui] %s\n", msg.c_str()); std::fflush(stderr);
    if (g_console) {
        QString line = QString::fromStdString(msg);
        QMetaObject::invokeMethod(g_console, [line] {
            console_follow_append(line, true);
        }, Qt::QueuedConnection);
    }
}
static cl_object cadgui_gui_log(cl_object s) { gui_log(lisp_string(s)); return ECL_NIL; }

// Append RAW text to the console, preserving its own newlines (unlike gui_log,
// which prefixes "[cadgui] " and adds a paragraph break): the command-line REPL
// transcript (*cadgui-console-hook*) uses this so `command:'/output/`result:'
// land verbatim. Queued onto the Qt main thread.
static void console_append(const std::string &text) {
    if (g_console) {
        QString t = QString::fromStdString(text);
        QMetaObject::invokeMethod(g_console, [t] {
            console_follow_append(t, false);
        }, Qt::QueuedConnection);
    }
}
static cl_object cadgui_console_append(cl_object s) { console_append(lisp_string(s)); return ECL_NIL; }

static void requestRepaint() {                   // ask the MAIN thread to repaint
    if (g_canvas)
        QMetaObject::invokeMethod(g_canvas, [] { if (g_canvas) g_canvas->update(); },
                                  Qt::QueuedConnection);
}

// ---- C functions the LISP runner thread calls -----------------------------
#ifdef CADGUI_TRACE
#  define CTRACE(...) do { std::fprintf(stderr, "[cadgui] " __VA_ARGS__); std::fprintf(stderr, "\n"); std::fflush(stderr); } while (0)
#else
#  define CTRACE(...) do {} while (0)
#endif

static cl_object cadgui_shell_await_input() {    // *cadgui-input-hook* -> "x,y" or a gesture token
    g_pointRequests++;                           // one more get-family request
    // cador publishes the exact read kind it is blocked on in *cadgui-pending-input*
    // (set by %cis-fill just before calling this hook). :string is the interactive
    // object-selection discriminator -- the canvas must feed a GESTURE token, not a
    // point -- so it is served from the separate line queue.
    bool sel = (eval_str("(if (eq clautolisp.cadgui:*cadgui-pending-input* :string) t nil)") != ECL_NIL);
    g_selecting = sel;
    CTRACE("runner: awaiting %s (request #%d)", sel ? "selection gesture" : "point",
           g_pointRequests.load());
    g_awaiting = true;  requestRepaint();        // show the crosshair / selection mode
    if (sel) {                                   // object-selection discriminator read
        std::string line = g_lineQueue.take();   // BLOCKS: "."/"W"/"C" or "" (end selection)
        g_awaiting = false; g_selecting = false; requestRepaint();
        CTRACE("runner: selection gesture '%s'", line.c_str());
        return ecl_make_simple_base_string(line.c_str(), (cl_index)line.size());
    }
    // Pull the draw command's pending-element preview (set by its form just before
    // this getpoint) so the canvas can ghost it to the cursor (B1). On the runner
    // thread, in the form's live context -- the re-entrant eval is safe (same as the
    // *cadgui-pending-input* read above).
    storePreview(pull_preview());
    QPointF w = g_pointQueue.take();             // BLOCKS the runner thread
    storePreview(PreviewSpec());                 // read answered: drop the ghost
    g_awaiting = false; requestRepaint();
    if (is_cancel_point(w)) {                     // Enter/Escape: an empty line
        CTRACE("runner: getpoint cancelled (empty line)");
        return ecl_make_simple_base_string("", 0);
    }
    CTRACE("runner: got point %.3g,%.3g", w.x(), w.y());
    char buf[80];
    std::snprintf(buf, sizeof buf, "%.10g,%.10g", w.x(), w.y());
    return ecl_make_simple_base_string(buf, (cl_index)std::strlen(buf));
}
static cl_object cadgui_shell_next_command() {   // blocks for the next command
    CTRACE("runner: waiting for command");
    Cmd c = g_cmdQueue.take();
    if (c.quit) { CTRACE("runner: quit"); return ECL_NIL; }
    CTRACE("runner: got command");
    return to_base_string(c.text);
}
static cl_object cadgui_shell_publish() {        // export a snapshot + repaint
    storeSnapshot(buildSnapshot());              // on the runner thread (owns CL)
    CTRACE("runner: published %zu prims", loadSnapshot().prims.size());
    requestRepaint();
    return ECL_NIL;
}

// ---- the view transform (pan / zoom, Y flipped) ---------------------------
struct View {
    double scale = 1.0, ox = 0.0, oy = 0.0;   // devX = ox + scale*wx; devY = oy - scale*wy
    QPointF toDev(double wx, double wy) const { return QPointF(ox + scale*wx, oy - scale*wy); }
    QPointF toWorld(double dx, double dy) const { return QPointF((dx - ox)/scale, (oy - dy)/scale); }
    void fit(double x0, double y0, double x1, double y1, int W, int H, double m) {
        double dw = std::max(1e-9, x1 - x0), dh = std::max(1e-9, y1 - y0);
        scale = std::min((W - 2*m)/dw, (H - 2*m)/dh);
        ox = W/2.0 - scale*(x0 + x1)/2.0;
        oy = H/2.0 + scale*(y0 + y1)/2.0;
    }
    void zoomAt(QPointF d, double f) {           // cursor-anchored zoom
        QPointF w = toWorld(d.x(), d.y());
        scale *= f;
        ox = d.x() - scale*w.x();
        oy = d.y() + scale*w.y();
    }
};

// text-hatch-rendering: fill a SOLID hatch primitive. Each boundary loop becomes a
// closed subpath of one QPainterPath, filled with the even-odd rule so inner loops
// (islands) punch holes, in the hatch's resolved colour. Pattern (non-SOLID) hatches
// are not FILL primitives and never reach here.
static void draw_fill_prim(QPainter &g, const Prim &pr, const View &view) {
    if (pr.loops.empty()) return;
    QColor col = (pr.r >= 0) ? QColor(pr.r, pr.g, pr.b) : aci_to_rgb(pr.aci);
    QPainterPath path;
    path.setFillRule(Qt::OddEvenFill);
    for (const auto &loop : pr.loops) {
        if (loop.size() < 6) continue;               // need at least a triangle
        path.moveTo(view.toDev(loop[0], loop[1]));
        for (size_t i = 2; i + 1 < loop.size(); i += 2)
            path.lineTo(view.toDev(loop[i], loop[i+1]));
        path.closeSubpath();
    }
    g.fillPath(path, QBrush(col));
}

// text-hatch-rendering: paint an MTEXT paragraph as TTF glyphs. The lines arrive
// already \P-split and inline-code-stripped; here the shell does the font-metric
// layout: word-wrap each line to the reference width (DXF 41) when set, stack the
// lines at CAD single-line spacing (5/3 of the text height times the DXF 44 factor),
// and anchor the block by the attachment point (DXF 71, 1-9: top/middle/bottom x
// left/centre/right). The font pixel size matches the glyph cap height to the CAD
// height, as draw_text_prim does. Per-span inline formatting and SHX stroke fonts
// are the follow-ons (deferred-cadgui-text-hatch-rendering).
// text-hatch-rendering: paint an MTEXT paragraph as formatted glyph runs. Each
// paragraph line is a run of spans (cador %scene-mtext-spans) carrying per-run
// height / width / oblique / colour / bold / italic / under-over-strike and stacked
// fractions; the shell lays them out left to right, word-wraps to the reference
// width, stacks the lines at CAD single spacing and anchors the block by the
// attachment point, under the entity rotation.
static void draw_mtext_prim(QPainter &g, const Prim &pr, const View &view) {
    if (pr.tspans.empty() || pr.theight <= 0.0) return;
    const double PI = 3.14159265358979323846;
    const double px = pr.theight * view.scale;        // entity char height, device px
    if (px < 3.0) return;                             // too small to read at this zoom
    const QColor entCol = (pr.r >= 0) ? QColor(pr.r, pr.g, pr.b) : aci_to_rgb(pr.aci);

    // Base pixel size whose CAP HEIGHT equals the entity height in device px (hfac 1).
    double basePx = px;
    {   QFont probe = g.font(); probe.setPixelSize(std::max(3, (int) std::lround(px)));
        QFontMetricsF m0(probe); double cap = m0.capHeight();
        if (cap > 0.5) basePx = px * px / cap; }

    auto spanPixels = [&](const MSpan &s, double factor) -> int {
        return std::max(3, (int) std::lround(basePx * (s.hfac > 0 ? s.hfac : 1.0) * factor)); };
    auto spanFont = [&](const MSpan &s, double factor) -> QFont {
        QFont f = g.font(); f.setPixelSize(spanPixels(s, factor));
        f.setBold(s.flags & 8); f.setItalic(s.flags & 16); return f; };
    auto spanColor = [&](const MSpan &s) -> QColor {
        return (s.aci >= 0) ? aci_to_rgb(s.aci) : entCol; };

    struct Tok { QString text; const MSpan *sp; int type; };   // 0 word, 1 space, 2 stack
    auto tokAdvance = [&](const Tok &t) -> double {
        const double wf = (t.sp->wfac > 0 ? t.sp->wfac : 1.0);
        if (t.type == 2) {
            QFont f = spanFont(*t.sp, 0.6); QFontMetricsF m(f);
            double a = std::max(m.horizontalAdvance(QString::fromUtf8(t.sp->num.c_str())),
                                m.horizontalAdvance(QString::fromUtf8(t.sp->den.c_str())));
            return (a + m.horizontalAdvance(' ') * 0.4) * wf;
        }
        QFont f = spanFont(*t.sp, 1.0); QFontMetricsF m(f);
        return m.horizontalAdvance(t.text) * wf;
    };

    const double refwPx = pr.trefw * view.scale;
    std::vector<std::vector<Tok>> disp;               // display lines after word-wrap
    for (const auto &para : pr.tspans) {
        std::vector<Tok> toks;
        for (const auto &s : para) {
            if (s.kind == "stack") { toks.push_back({QString(), &s, 2}); continue; }
            QString t = QString::fromUtf8(s.text.c_str());
            int i = 0, n = t.size();
            while (i < n) {
                if (t[i] == ' ') { int j = i; while (j < n && t[j] == ' ') ++j;
                    toks.push_back({QString(j - i, ' '), &s, 1}); i = j; }
                else { int j = i; while (j < n && t[j] != ' ') ++j;
                    toks.push_back({t.mid(i, j - i), &s, 0}); i = j; }
            }
        }
        if (refwPx <= 1.0) { disp.push_back(toks); continue; }
        std::vector<Tok> cur; double w = 0;
        for (const auto &tk : toks) {
            double a = tokAdvance(tk);
            if (tk.type == 1) { if (!cur.empty()) { cur.push_back(tk); w += a; } continue; }
            if (!cur.empty() && w + a > refwPx) {
                while (!cur.empty() && cur.back().type == 1) { w -= tokAdvance(cur.back()); cur.pop_back(); }
                disp.push_back(cur); cur.clear(); w = 0;
            }
            cur.push_back(tk); w += a;
        }
        while (!cur.empty() && cur.back().type == 1) cur.pop_back();
        disp.push_back(cur);
    }

    auto drawStack = [&](const MSpan &s, double x, double baseline) {
        QFont f = spanFont(s, 0.6); QFontMetricsF m(f);
        QString num = QString::fromUtf8(s.num.c_str()), den = QString::fromUtf8(s.den.c_str());
        double aNum = m.horizontalAdvance(num), aDen = m.horizontalAdvance(den);
        double wmax = std::max(aNum, aDen), gap = m.height() * 0.15, wf = (s.wfac > 0 ? s.wfac : 1.0);
        QColor c = spanColor(s);
        g.save(); g.translate(x, baseline); if (wf != 1.0) g.scale(wf, 1.0);
        g.setFont(f); g.setPen(c);
        g.drawText(QPointF((wmax - aNum) / 2.0, -gap - m.descent()), num);      // numerator above
        g.drawText(QPointF((wmax - aDen) / 2.0, m.ascent() + gap), den);        // denominator below
        if (s.bar != 0) {
            QPen bp(c); bp.setWidthF(std::max(1.0, f.pixelSize() / 14.0)); g.setPen(bp);
            if (s.bar == 2) g.drawLine(QPointF(0, m.ascent() * 0.6), QPointF(wmax, -m.ascent() * 0.6));
            else            g.drawLine(QPointF(0, 0), QPointF(wmax, 0));
        }
        g.restore();
    };

    QFontMetricsF baseFm(([&]{ QFont f = g.font(); f.setPixelSize(std::max(3, (int) std::lround(basePx))); return f; })());
    const double step = px * (5.0 / 3.0) * (pr.tspacing > 0 ? pr.tspacing : 1.0);
    const int nlines = (int) disp.size();
    const double Hpx = nlines * step;
    const int hcol = (pr.tattach - 1) % 3;           // 0 left, 1 centre, 2 right
    const int vrow = (pr.tattach - 1) / 3;           // 0 top, 1 middle, 2 bottom
    const double ytop = (vrow == 1) ? -Hpx / 2.0 : (vrow == 2) ? -Hpx : 0.0;
    g.save();
    g.translate(view.toDev(pr.tx, pr.ty));
    g.rotate(-pr.trot);                              // world CCW -> device (Y-down)
    for (int k = 0; k < nlines; ++k) {
        const auto &line = disp[k];
        double lineAdv = 0; for (const auto &t : line) lineAdv += tokAdvance(t);
        double x = (hcol == 1) ? -lineAdv / 2.0 : (hcol == 2) ? -lineAdv : 0.0;
        double baseline = ytop + k * step + baseFm.ascent();
        for (const auto &t : line) {
            double adv = tokAdvance(t);
            if (t.type == 1) { x += adv; continue; }
            if (t.type == 2) { drawStack(*t.sp, x, baseline); x += adv; continue; }
            QFont f = spanFont(*t.sp, 1.0); QColor c = spanColor(*t.sp);
            double wf = (t.sp->wfac > 0 ? t.sp->wfac : 1.0);
            QFontMetricsF m(f);
            double w = m.horizontalAdvance(t.text);
            g.save(); g.translate(x, baseline); if (wf != 1.0) g.scale(wf, 1.0);
            if (t.sp->obl != 0.0) g.shear(-std::tan(t.sp->obl * PI / 180.0), 0.0);
            g.setFont(f); g.setPen(c);
            g.drawText(QPointF(0, 0), t.text);
            if (t.sp->flags & 7) {                   // under / over / strike
                QPen lp(c); lp.setWidthF(std::max(1.0, f.pixelSize() / 14.0)); g.setPen(lp);
                if (t.sp->flags & 1) g.drawLine(QPointF(0, m.descent() * 0.6), QPointF(w, m.descent() * 0.6));
                if (t.sp->flags & 2) g.drawLine(QPointF(0, -m.ascent()), QPointF(w, -m.ascent()));
                if (t.sp->flags & 4) g.drawLine(QPointF(0, -m.xHeight() * 0.5), QPointF(w, -m.xHeight() * 0.5));
            }
            g.restore();
            x += adv;
        }
    }
    g.restore();
}

// Paint the pending-element ghost (B1): PV is what the active draw command
// published; CURWORLD is the live cursor in world coordinates. A dashed, pale-blue
// overlay. All geometry is parametrised in WORLD coordinates and mapped through
// VIEW.toDev per vertex, so it is correct under the flipped-Y view transform.
static void paintPreview(QPainter &g, const View &view, const PreviewSpec &pv,
                         QPointF curWorld) {
    if (pv.kind.empty() || pv.pts.empty()) return;
    const double kPi = 3.14159265358979323846;
    QPen pen(QColor(150, 200, 255, 210)); pen.setWidthF(1.4); pen.setStyle(Qt::DashLine);
    g.setPen(pen); g.setBrush(Qt::NoBrush);
    if (pv.kind == "SEGMENT") {
        g.drawLine(view.toDev(pv.pts[0].x(), pv.pts[0].y()),
                   view.toDev(curWorld.x(), curWorld.y()));
    } else if (pv.kind == "POLYLINE") {
        QVector<QPointF> dev;
        for (const QPointF &p : pv.pts) dev.push_back(view.toDev(p.x(), p.y()));
        dev.push_back(view.toDev(curWorld.x(), curWorld.y()));   // rubber to cursor
        if (dev.size() >= 2) g.drawPolyline(dev.constData(), dev.size());
    } else if (pv.kind == "CIRCLE") {
        QPointF c = pv.pts[0];
        double r = std::hypot(curWorld.x() - c.x(), curWorld.y() - c.y());
        g.drawEllipse(view.toDev(c.x(), c.y()), r * view.scale, r * view.scale);
    } else if (pv.kind == "ELLIPSE" && pv.pts.size() >= 2) {
        QPointF p1 = pv.pts[0], p2 = pv.pts[1];
        QPointF mid((p1.x() + p2.x()) / 2.0, (p1.y() + p2.y()) / 2.0);
        double a = std::hypot(p2.x() - p1.x(), p2.y() - p1.y()) / 2.0;   // semi-major (world)
        double ux = (a > 1e-9) ? (p2.x() - p1.x()) / (2 * a) : 1.0;      // unit major axis
        double uy = (a > 1e-9) ? (p2.y() - p1.y()) / (2 * a) : 0.0;
        double b = std::hypot(curWorld.x() - mid.x(), curWorld.y() - mid.y()); // semi-minor
        QVector<QPointF> dev;
        const int N = 48;
        for (int i = 0; i <= N; ++i) {
            double t = 2 * kPi * i / N;
            double wx = mid.x() + a * std::cos(t) * ux - b * std::sin(t) * uy;
            double wy = mid.y() + a * std::cos(t) * uy + b * std::sin(t) * ux;
            dev.push_back(view.toDev(wx, wy));
        }
        g.drawPolyline(dev.constData(), dev.size());
    }
}

// Paint the current pick's grips (B3): a small fixed-size handle at each grip --
// a square for VERTEX / MOVE, a diamond for RADIUS -- in the unselected-grip
// colour. Device-space markers (a constant screen size, like the vendors), so they
// do not scale with zoom.
static void paintGrips(QPainter &g, const View &view, const std::vector<Grip> &grips,
                       int hot = -1) {
    if (grips.empty()) return;
    const double h = 3.5;                      // half marker size, px
    const QColor cold(90, 150, 255);           // AutoCAD-ish unselected grip blue
    const QColor warm(255, 120, 70);           // the hovered/grabbed (hot) grip -- warm orange
    for (int i = 0; i < (int)grips.size(); ++i) {
        const Grip &gp = grips[i];
        bool isHot = (i == hot);
        g.setPen(QPen(isHot ? QColor(255, 235, 215) : QColor(225, 235, 255), isHot ? 1.5 : 1.0));
        g.setBrush(isHot ? warm : cold);
        QPointF d = view.toDev(gp.x, gp.y);
        if (gp.role == "RADIUS") {             // diamond
            QPointF pts[4] = { QPointF(d.x(), d.y() - h - 1), QPointF(d.x() + h + 1, d.y()),
                               QPointF(d.x(), d.y() + h + 1), QPointF(d.x() - h - 1, d.y()) };
            g.drawConvexPolygon(pts, 4);
        } else if (gp.role == "EDGE") {        // triangle (polyline segment midpoint)
            QPointF pts[3] = { QPointF(d.x(), d.y() - h - 1.5), QPointF(d.x() + h + 1.5, d.y() + h),
                               QPointF(d.x() - h - 1.5, d.y() + h) };
            g.drawConvexPolygon(pts, 3);
        } else {                               // square (VERTEX / MOVE)
            g.drawRect(QRectF(d.x() - h, d.y() - h, 2 * h, 2 * h));
        }
    }
    g.setBrush(Qt::NoBrush);
}

// Paint the active object-snap marker (slice 3d): a green glyph at the snapped
// point whose shape names the snap type -- triangle (midpoint), circle (centre),
// diamond (quadrant), crossed square (node), square (endpoint / insertion /
// default). Device-space, a constant screen size, like the vendors' markers.
static void paintSnapMarker(QPainter &g, QPointF d, const std::string &type) {
    const double h = 5.0;
    g.setPen(QPen(QColor(60, 230, 130), 1.8));     // AutoCAD-ish green snap marker
    g.setBrush(Qt::NoBrush);
    if (type == "MIDPOINT") {
        QPointF p[3] = { QPointF(d.x(), d.y() - h), QPointF(d.x() + h, d.y() + h),
                         QPointF(d.x() - h, d.y() + h) };
        g.drawConvexPolygon(p, 3);
    } else if (type == "CENTER") {
        g.drawEllipse(d, h, h);
    } else if (type == "QUADRANT") {
        QPointF p[4] = { QPointF(d.x(), d.y() - h - 1), QPointF(d.x() + h + 1, d.y()),
                         QPointF(d.x(), d.y() + h + 1), QPointF(d.x() - h - 1, d.y()) };
        g.drawConvexPolygon(p, 4);
    } else if (type == "NODE") {
        g.drawRect(QRectF(d.x() - h, d.y() - h, 2 * h, 2 * h));
        g.drawLine(QPointF(d.x() - h, d.y() - h), QPointF(d.x() + h, d.y() + h));
        g.drawLine(QPointF(d.x() - h, d.y() + h), QPointF(d.x() + h, d.y() - h));
    } else {                                        // ENDPOINT / INSERTION: square
        g.drawRect(QRectF(d.x() - h, d.y() - h, 2 * h, 2 * h));
    }
}

// Paint the dynamic-input box (slice 3e): the command's real prompt and the text
// being typed, in a small panel floating just off the cursor, with a caret --
// AutoCAD's dynamic input. Device space. TYPED mirrors the command line's current
// contents so what the user types shows at the cursor as well as on the command
// line.
static void paintDynInput(QPainter &g, QPointF cursor, const QString &prompt, const QString &typed) {
    QString shown = prompt;
    if (!typed.isEmpty()) shown += "  " + typed + "|";       // caret after the typed text
    QFontMetrics fm(g.font());
    qreal w = fm.horizontalAdvance(shown) + 14;
    qreal h = fm.height() + 8;
    QPointF o = cursor + QPointF(16, 16);
    QRectF box(o.x(), o.y(), w, h);
    g.setPen(QPen(QColor(255, 210, 90), 1.0));
    g.setBrush(QColor(30, 34, 40, 220));
    g.drawRoundedRect(box, 4, 4);
    g.setPen(QColor(235, 235, 215));
    g.drawText(box.adjusted(7, 0, -4, 0), Qt::AlignVCenter | Qt::AlignLeft, shown);
    g.setBrush(Qt::NoBrush);
}

// ---- the canvas: paints the SNAPSHOT (read cross-thread, under the lock) ----
class Canvas : public QWidget {
public:
    View view;
    bool haveFit = false;
    QPointF cursorDev;
    // The command line to route typing to. On a CAD the command line always holds
    // the keyboard: the canvas never swallows letters. Ordinary keystrokes are
    // forwarded here; view ops (zoom extents) are toolbar/menu/command actions,
    // not bare-letter canvas keys. Set by the window after it builds the edit.
    QLineEdit *commandEdit = nullptr;

    // ClickFocus: clicking the canvas to pick a point also gives it keyboard focus,
    // so a following Enter/Escape reaches keyPressEvent to end a variable-point pick.
    // MouseTracking: mouseMoveEvent fires with no button held, so the pick crosshair
    // and the B1 pending-element ghost follow the cursor between clicks.
    Canvas() { setFocusPolicy(Qt::ClickFocus); setMouseTracking(true); }

    void refresh() { if (!haveFit) zoomExtents(); update(); }   // snapshot already stored
    void zoomExtents() {
        Snapshot s = loadSnapshot();
        if (s.haveExtents) { view.fit(s.x0, s.y0, s.x1, s.y1, width(), height(), 28); haveFit = true; }
        update();
    }
protected:
    // Feed the finished selection gesture: a plain click (no drag) picks the one
    // entity under it ("." + the point); a drag-box window/crossing-selects
    // (direction chooses: left->right = window "W", right->left = crossing "C"),
    // feeding the mode token then the two world corners. See +cadgui-select-body+.
    // The single-pick token is "." (NOT "P", which is the typed Previous keyword).
    void feedSelectGesture() {
        QPointF a = view.toWorld(selPressDev.x(), selPressDev.y());
        if (selDragging) {
            QPointF b = view.toWorld(selCurDev.x(), selCurDev.y());
            g_lineQueue.put((selCurDev.x() >= selPressDev.x()) ? std::string("W")
                                                              : std::string("C"));
            g_pointQueue.put(a);                 // corner 1  (ssget's first getpoint)
            g_pointQueue.put(b);                 // corner 2  (ssget's second getpoint)
        } else {
            g_lineQueue.put(std::string("."));   // pick: entsel reads the point next
            g_pointQueue.put(a);
        }
    }
    // Feed the finished fence/polygon LASSO (see +cadgui-select-body+): the mode
    // token then each world vertex, then a cancel point (the empty line that ends
    // the vertex getpoint loop). Shift builds a polygon (WP/CP by direction), Ctrl
    // a fence (F, an open polyline).
    void feedLasso() {
        g_lineQueue.put(std::string(lasso_mode(selPolyWorld, lassoFence)));
        for (const QPointF &v : selPolyWorld) g_pointQueue.put(v);
        g_pointQueue.put(cancel_point());        // end the vertex loop
    }
    void mousePressEvent(QMouseEvent *e) override {
        if (e->button() == Qt::LeftButton && g_awaiting.load()) {
            if (g_selecting.load()) {            // object-selection gesture
                bool mod = (e->modifiers() & (Qt::ShiftModifier | Qt::ControlModifier));
                if (lassoActive || mod) {        // build a polygon/fence lasso vertex by vertex
                    if (!lassoActive) { lassoActive = true;
                                        lassoFence = (e->modifiers() & Qt::ControlModifier); }
                    selPolyWorld.push_back(view.toWorld(e->position().x(), e->position().y()));
                    update();
                } else {                         // begin a drag-box (decide W/C on release)
                    selPressed = true; selDragging = false;
                    selPressDev = selCurDev = e->position();
                }
            } else {                             // a plain point pick
                g_pointQueue.put(view.toWorld(e->position().x(), e->position().y()));
            }
        } else if (e->button() == Qt::MiddleButton) { panning = true; panFrom = e->position(); }
    }
    void mouseMoveEvent(QMouseEvent *e) override {
        cursorDev = e->position();
        if (selPressed) {                        // track the rubber-band box
            selCurDev = e->position();
            if ((selCurDev - selPressDev).manhattanLength() > 3) selDragging = true;
        }
        if (panning) { QPointF d = e->position() - panFrom; view.ox += d.x(); view.oy += d.y();
                       panFrom = e->position(); }
        update();
    }
    void mouseReleaseEvent(QMouseEvent *e) override {
        if (e->button() == Qt::MiddleButton) panning = false;
        else if (e->button() == Qt::LeftButton && selPressed) {
            selPressed = false;
            selCurDev = e->position();            // the release point is the box's final corner
            if ((selCurDev - selPressDev).manhattanLength() > 3) selDragging = true;
            feedSelectGesture();
            selDragging = false; update();
        }
    }
    void wheelEvent(QWheelEvent *e) override {
        double f = (e->angleDelta().y() > 0) ? 1.15 : 1.0/1.15;
        view.zoomAt(e->position(), f); update();
    }
    void keyPressEvent(QKeyEvent *e) override {
        // Enter/Escape while a read is pending ends it with an empty line: a
        // variable-point command (the LINE chain) terminates, and the object-
        // selection loop (:string) closes its selection.
        if ((e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter ||
             e->key() == Qt::Key_Escape) && g_awaiting.load()) {
            if (lassoActive) {                   // commit (or, if too few vertices, drop) the lasso
                if ((int)selPolyWorld.size() >= (lassoFence ? 2 : 3)) feedLasso();
                lassoActive = false; lassoFence = false; selPolyWorld.clear(); update();
            } else if (g_selecting.load()) g_lineQueue.put(std::string());  // end selection
            else                    g_pointQueue.put(cancel_point());
            return;
        }
        // Everything else is keyboard input for the command line (letters, digits,
        // Enter-to-submit): forward it there and move the keyboard focus with it, so
        // typing a command never gets lost on the canvas. (Zoom Extents moved off
        // the bare 'e' key -- it is a toolbar/menu action.)
        if (commandEdit) {
            commandEdit->setFocus(Qt::OtherFocusReason);
            QApplication::sendEvent(commandEdit, e);
            return;
        }
        QWidget::keyPressEvent(e);
    }
    void paintEvent(QPaintEvent *) override {
        Snapshot s = loadSnapshot();                             // read cross-thread
        QPainter g(this);
        g.setRenderHint(QPainter::Antialiasing, true);
        g.fillRect(rect(), QColor(18, 22, 30));
        g.setPen(QPen(QColor(55, 64, 78), 1.0));                 // axes
        g.drawLine(view.toDev(-1e5,0), view.toDev(1e5,0));
        g.drawLine(view.toDev(0,-1e5), view.toDev(0,1e5));
        for (const Prim &pr : s.prims) {
            if (pr.kind == "TEXT") { draw_text_prim(g, pr, view.toDev(pr.tx, pr.ty), view.scale); continue; }
            if (pr.kind == "MTEXT") { draw_mtext_prim(g, pr, view); continue; }
            if (pr.kind == "FILL") { draw_fill_prim(g, pr, view); continue; }
            g.setPen(pen_for_prim(pr, view.scale));
            QVector<QPointF> poly;
            for (size_t i = 0; i + 1 < pr.pts.size(); i += 2)
                poly.push_back(view.toDev(pr.pts[i], pr.pts[i+1]));
            if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
            if (poly.size() >= 2) g.drawPolyline(poly.constData(), poly.size());
            else if (poly.size() == 1) g.drawPoint(poly.first());
        }
        // The entsel selection, overdrawn highlighted (thick dashed white).
        if (!s.selected.empty()) {
            QPen hp(QColor(255, 255, 255)); hp.setWidthF(3.0);
            hp.setStyle(Qt::DashLine); g.setPen(hp);
            for (const Prim &pr : s.selected) {
                QVector<QPointF> poly;
                for (size_t i = 0; i + 1 < pr.pts.size(); i += 2)
                    poly.push_back(view.toDev(pr.pts[i], pr.pts[i+1]));
                if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
                if (poly.size() >= 2) g.drawPolyline(poly.constData(), poly.size());
                else if (poly.size() == 1) g.drawPoint(poly.first());
            }
        }
        paintGrips(g, view, s.grips);                            // the selection's grips (B3)
        if (g_awaiting.load()) {                                 // crosshair while picking
            g.setPen(QPen(QColor(120, 220, 160), 1.0));
            g.drawLine(QPointF(0, cursorDev.y()), QPointF(width(), cursorDev.y()));
            g.drawLine(QPointF(cursorDev.x(), 0), QPointF(cursorDev.x(), height()));
            // the pending-element ghost, following the cursor (B1)
            paintPreview(g, view, loadPreview(), view.toWorld(cursorDev.x(), cursorDev.y()));
        }
        // The rubber-band selection box: solid green = window (L->R, entities wholly
        // inside); dashed blue = crossing (R->L, also entities it touches) -- the
        // BricsCAD convention, so the box LOOKS like the selection it will make.
        if (selPressed && selDragging) {
            bool window = (selCurDev.x() >= selPressDev.x());
            QColor edge = window ? QColor(120, 220, 160) : QColor(120, 180, 230);
            QPen pen(edge); pen.setWidthF(1.2);
            pen.setStyle(window ? Qt::SolidLine : Qt::DashLine);
            g.setPen(pen);
            QRectF box = QRectF(selPressDev, selCurDev).normalized();
            g.fillRect(box, QColor(edge.red(), edge.green(), edge.blue(), 40));
            g.drawRect(box);
        }
        // The lasso in progress: a polygon (dashed, closed to the first vertex to
        // preview the enclosed region) or a fence (solid, left open).
        if (lassoActive && !selPolyWorld.isEmpty()) {
            QColor edge = lassoFence ? QColor(230, 180, 120) : QColor(160, 210, 120);
            QPen pen(edge); pen.setWidthF(1.2);
            pen.setStyle(lassoFence ? Qt::SolidLine : Qt::DashLine);
            g.setPen(pen);
            QVector<QPointF> dev;
            for (const QPointF &v : selPolyWorld) dev.push_back(view.toDev(v.x(), v.y()));
            if (!lassoFence && dev.size() >= 2) dev.push_back(dev.first());
            if (dev.size() >= 2) g.drawPolyline(dev.constData(), dev.size());
            for (const QPointF &d : dev) g.drawEllipse(d, 2.5, 2.5);
        }
    }
private:
    bool panning = false; QPointF panFrom;
    // Rubber-band selection gesture state (only while g_selecting): press anchor,
    // current corner, and whether it has moved far enough to be a box (vs a click).
    bool selPressed = false, selDragging = false;
    QPointF selPressDev, selCurDev;
    // Polygon/fence lasso state: vertices accumulated (world), fence vs polygon.
    bool lassoActive = false, lassoFence = false;
    QVector<QPointF> selPolyWorld;
};

// ---- the main window ------------------------------------------------------
class MainWindow : public QWidget {
public:
    Canvas *canvas; QLineEdit *cmd;
    MainWindow() {
        auto *lay = new QVBoxLayout(this); lay->setContentsMargins(0,0,0,0); lay->setSpacing(0);
        // The menu bar: the first GUI surface wired through the action layer.
        // Each state-mutating item posts a (cadgui-invoke-action ...) form to the
        // runner (post_action); its binding is declared on the Lisp side in
        // cadgui-register-builtin-driveability, and the driveability guard FAILS
        // the build if a bound signal names no registered action. View-only items
        // (Zoom Extents) and Quit mutate no model state, so they act directly on
        // the widgets and are deliberately NOT bound. The menu signal STRINGS
        // here mirror the Lisp bindings ("menu/File/New", "menu/Draw/Line", ...).
        buildMenuBar(lay);
        buildRibbon(lay);                        // a toolbar: the SAME actions, as buttons
        canvas = new Canvas; canvas->setMinimumSize(480, 360);
        cmd = new QLineEdit; cmd->setPlaceholderText("command: e.g. (command \"CIRCLE\" (getpoint) 5.0)");
        lay->addWidget(canvas, 1); lay->addWidget(cmd, 0);
        QObject::connect(cmd, &QLineEdit::returnPressed, this, [this] {
            std::string s = cmd->text().toStdString(); cmd->clear();
            if (!s.empty()) post_eval_command(s);   // "command-line-submit" -> :eval-command
        });
        canvas->commandEdit = cmd;                   // route canvas typing to the command line
        cmd->setFocus();                             // the command line holds the keyboard by default
    }
private:
    void buildMenuBar(QVBoxLayout *lay) {
        auto *mb = new QMenuBar(this);
        QMenu *file = mb->addMenu("&File");
        QAction *aNew = file->addAction("&New Drawing");
        aNew->setShortcut(QKeySequence::New);                    // menu/File/New -> :new-drawing
        QObject::connect(aNew, &QAction::triggered, this, [] { post_action(":new-drawing"); });
        file->addSeparator();
        QAction *aQuit = file->addAction("&Quit");               // view/app only: not bound
        aQuit->setShortcut(QKeySequence::Quit);
        QObject::connect(aQuit, &QAction::triggered, this, [] { QApplication::quit(); });
        QMenu *draw = mb->addMenu("&Draw");
        QAction *aLine = draw->addAction("&Line");               // menu/Draw/Line -> :draw-line
        QObject::connect(aLine, &QAction::triggered, this, [] { post_action(":draw-line"); });
        QAction *aLines = draw->addAction("Line &Chain");        // menu/Draw/Lines -> :draw-lines
        QObject::connect(aLines, &QAction::triggered, this, [] { post_action(":draw-lines"); });
        QAction *aCircle = draw->addAction("&Circle");           // menu/Draw/Circle -> :draw-circle
        QObject::connect(aCircle, &QAction::triggered, this, [] { post_action(":draw-circle"); });
        QAction *aArc = draw->addAction("&Arc");                 // menu/Draw/Arc -> :draw-arc
        QObject::connect(aArc, &QAction::triggered, this, [] { post_action(":draw-arc"); });
        QAction *aRect = draw->addAction("&Rectangle");          // menu/Draw/Rectangle -> :draw-rectangle
        QObject::connect(aRect, &QAction::triggered, this, [] { post_action(":draw-rectangle"); });
        QAction *aPoly = draw->addAction("&Polygon");            // menu/Draw/Polygon -> :draw-polygon
        QObject::connect(aPoly, &QAction::triggered, this, [] { post_action(":draw-polygon"); });
        QAction *aEllipse = draw->addAction("&Ellipse");         // menu/Draw/Ellipse -> :draw-ellipse
        QObject::connect(aEllipse, &QAction::triggered, this, [] { post_action(":draw-ellipse"); });
        QAction *aPoint = draw->addAction("Poin&t");             // menu/Draw/Point -> :draw-point
        QObject::connect(aPoint, &QAction::triggered, this, [] { post_action(":draw-point"); });
        QAction *aSpline = draw->addAction("&Spline");           // menu/Draw/Spline -> :draw-spline
        QObject::connect(aSpline, &QAction::triggered, this, [] { post_action(":draw-spline"); });
        QAction *aDonut = draw->addAction("&Donut");             // menu/Draw/Donut -> :draw-donut
        QObject::connect(aDonut, &QAction::triggered, this, [] { post_action(":draw-donut"); });
        QAction *aPolyline = draw->addAction("Pol&yline");       // menu/Draw/Polyline -> :draw-polyline
        QObject::connect(aPolyline, &QAction::triggered, this, [] { post_action(":draw-polyline"); });
        QAction *aSolid = draw->addAction("S&olid");             // menu/Draw/Solid -> :draw-solid
        QObject::connect(aSolid, &QAction::triggered, this, [] { post_action(":draw-solid"); });
        QAction *aMline = draw->addAction("&Multiline");         // menu/Draw/Multiline -> :draw-mline
        QObject::connect(aMline, &QAction::triggered, this, [] { post_action(":draw-mline"); });
        QAction *aHatch = draw->addAction("&Hatch");             // menu/Draw/Hatch -> :hatch
        QObject::connect(aHatch, &QAction::triggered, this, [] { post_action(":hatch"); });
        QAction *aBoundary = draw->addAction("&Boundary");       // menu/Draw/Boundary -> :boundary
        QObject::connect(aBoundary, &QAction::triggered, this, [] { post_action(":boundary"); });
        QAction *aHatchEdit = draw->addAction("Hatch &Edit");    // menu/Draw/HatchEdit -> :hatchedit
        QObject::connect(aHatchEdit, &QAction::triggered, this, [] { post_action(":hatchedit"); });
        QAction *aCircleDlg = draw->addAction("Circle by &Parameters...");  // dialog/add-circle
        QObject::connect(aCircleDlg, &QAction::triggered, this, [this] { openAddCircleDialog(); });
        QMenu *modify = mb->addMenu("&Modify");
        QAction *aGrip = modify->addAction("Grip &Stretch");     // menu/Modify/Grip Stretch -> :grip-stretch
        QObject::connect(aGrip, &QAction::triggered, this, [] { post_action(":grip-stretch"); });
        QAction *aMove = modify->addAction("&Move");             // menu/Modify/Move -> :move
        QObject::connect(aMove, &QAction::triggered, this, [] { post_action(":move"); });
        QAction *aErase = modify->addAction("&Erase");           // menu/Modify/Erase -> :erase
        QObject::connect(aErase, &QAction::triggered, this, [] { post_action(":erase"); });
        QAction *aCopy = modify->addAction("&Copy");             // menu/Modify/Copy -> :copy
        QObject::connect(aCopy, &QAction::triggered, this, [] { post_action(":copy"); });
        QAction *aRotate = modify->addAction("&Rotate");         // menu/Modify/Rotate -> :rotate
        QObject::connect(aRotate, &QAction::triggered, this, [] { post_action(":rotate"); });
        QAction *aScale = modify->addAction("&Scale");           // menu/Modify/Scale -> :scale
        QObject::connect(aScale, &QAction::triggered, this, [] { post_action(":scale"); });
        QAction *aMirror = modify->addAction("Mirro&r");         // menu/Modify/Mirror -> :mirror
        QObject::connect(aMirror, &QAction::triggered, this, [] { post_action(":mirror"); });
        QAction *aOffset = modify->addAction("&Offset");         // menu/Modify/Offset -> :offset
        QObject::connect(aOffset, &QAction::triggered, this, [] { post_action(":offset"); });
        QAction *aExplode = modify->addAction("E&xplode");       // menu/Modify/Explode -> :explode
        QObject::connect(aExplode, &QAction::triggered, this, [] { post_action(":explode"); });
        QAction *aBreak = modify->addAction("&Break");           // menu/Modify/Break -> :break
        QObject::connect(aBreak, &QAction::triggered, this, [] { post_action(":break"); });
        QAction *aFillet = modify->addAction("&Fillet");         // menu/Modify/Fillet -> :fillet
        QObject::connect(aFillet, &QAction::triggered, this, [] { post_action(":fillet"); });
        QAction *aChamfer = modify->addAction("C&hamfer");       // menu/Modify/Chamfer -> :chamfer
        QObject::connect(aChamfer, &QAction::triggered, this, [] { post_action(":chamfer"); });
        QAction *aStretch = modify->addAction("&Stretch");       // menu/Modify/Stretch -> :stretch
        QObject::connect(aStretch, &QAction::triggered, this, [] { post_action(":stretch"); });
        QAction *aLengthen = modify->addAction("&Lengthen");     // menu/Modify/Lengthen -> :lengthen
        QObject::connect(aLengthen, &QAction::triggered, this, [] { post_action(":lengthen"); });
        QAction *aMatch = modify->addAction("Match &Properties"); // menu/Modify/MatchProp -> :matchprop
        QObject::connect(aMatch, &QAction::triggered, this, [] { post_action(":matchprop"); });
        QAction *aTrim = modify->addAction("&Trim");             // menu/Modify/Trim -> :trim
        QObject::connect(aTrim, &QAction::triggered, this, [] { post_action(":trim"); });
        QAction *aExtend = modify->addAction("E&xtend");         // menu/Modify/Extend -> :extend
        QObject::connect(aExtend, &QAction::triggered, this, [] { post_action(":extend"); });
        QAction *aArrayR = modify->addAction("Rectangular &Array"); // menu/Modify/ArrayRect -> :array-rect
        QObject::connect(aArrayR, &QAction::triggered, this, [] { post_action(":array-rect"); });
        QAction *aArrayP = modify->addAction("&Polar Array");    // menu/Modify/ArrayPolar -> :array-polar
        QObject::connect(aArrayP, &QAction::triggered, this, [] { post_action(":array-polar"); });
        QAction *aArray3 = modify->addAction("&3D Array");       // menu/Modify/Array3D -> :array-3d
        QObject::connect(aArray3, &QAction::triggered, this, [] { post_action(":array-3d"); });
        QAction *aAlign = modify->addAction("Ali&gn");           // menu/Modify/Align -> :align
        QObject::connect(aAlign, &QAction::triggered, this, [] { post_action(":align"); });
        QAction *aOverkill = modify->addAction("&Overkill");     // menu/Modify/Overkill -> :overkill
        QObject::connect(aOverkill, &QAction::triggered, this, [] { post_action(":overkill"); });
        QAction *aXplode = modify->addAction("&Xplode");         // menu/Modify/Xplode -> :xplode
        QObject::connect(aXplode, &QAction::triggered, this, [] { post_action(":xplode"); });
        QAction *aRotate3d = modify->addAction("3D &Rotate");    // menu/Modify/Rotate3D -> :rotate3d
        QObject::connect(aRotate3d, &QAction::triggered, this, [] { post_action(":rotate3d"); });
        QAction *aChProp = modify->addAction("Change &Properties");// menu/Modify/ChProp -> :chprop
        QObject::connect(aChProp, &QAction::triggered, this, [] { post_action(":chprop"); });
        QAction *aChange = modify->addAction("C&hange Point");   // menu/Modify/Change -> :change
        QObject::connect(aChange, &QAction::triggered, this, [] { post_action(":change"); });
        QAction *aFlatten = modify->addAction("F&latten");       // menu/Modify/Flatten -> :flatten
        QObject::connect(aFlatten, &QAction::triggered, this, [] { post_action(":flatten"); });
        QAction *aArrayPath = modify->addAction("Path &Array");  // menu/Modify/ArrayPath -> :array-path
        QObject::connect(aArrayPath, &QAction::triggered, this, [] { post_action(":array-path"); });
        QAction *aJoin = modify->addAction("&Join");             // menu/Modify/Join -> :join
        QObject::connect(aJoin, &QAction::triggered, this, [] { post_action(":join"); });
        QAction *aDivide = modify->addAction("Di&vide");         // menu/Modify/Divide -> :divide
        QObject::connect(aDivide, &QAction::triggered, this, [] { post_action(":divide"); });
        QAction *aMeasure = modify->addAction("&Measure");       // menu/Modify/Measure -> :measure
        QObject::connect(aMeasure, &QAction::triggered, this, [] { post_action(":measure"); });
        QAction *aSetbl = modify->addAction("Set By La&yer");    // menu/Modify/SetByLayer -> :setbylayer
        QObject::connect(aSetbl, &QAction::triggered, this, [] { post_action(":setbylayer"); });
        QAction *aAddSel = modify->addAction("Add Se&lected");   // menu/Modify/AddSelected -> :add-selected
        QObject::connect(aAddSel, &QAction::triggered, this, [] { post_action(":add-selected"); });
        QAction *aPEdit = modify->addAction("Edit Pol&yline");   // menu/Modify/PEdit -> :pedit
        QObject::connect(aPEdit, &QAction::triggered, this, [] { post_action(":pedit"); });
        QAction *aCvt = modify->addAction("&Convert Polyline");  // menu/Modify/ConvertPoly -> :convertpoly
        QObject::connect(aCvt, &QAction::triggered, this, [] { post_action(":convertpoly"); });
        QMenu *annotate = mb->addMenu("&Annotate");
        QAction *aText = annotate->addAction("&Text");           // menu/Annotate/Text -> :draw-text
        QObject::connect(aText, &QAction::triggered, this, [] { post_action(":draw-text"); });
        QAction *aMText = annotate->addAction("&MText");         // menu/Annotate/MText -> :draw-mtext
        QObject::connect(aMText, &QAction::triggered, this, [] { post_action(":draw-mtext"); });
        QAction *aDimLinear = annotate->addAction("&Linear");       // menu/Annotate/Linear -> :dim-linear
        QObject::connect(aDimLinear, &QAction::triggered, this, [] { post_action(":dim-linear"); });
        QAction *aDimAligned = annotate->addAction("&Aligned");     // menu/Annotate/Aligned -> :dim-aligned
        QObject::connect(aDimAligned, &QAction::triggered, this, [] { post_action(":dim-aligned"); });
        QAction *aDimAngular = annotate->addAction("A&ngular");     // menu/Annotate/Angular -> :dim-angular
        QObject::connect(aDimAngular, &QAction::triggered, this, [] { post_action(":dim-angular"); });
        QAction *aDimRadius = annotate->addAction("&Radius");       // menu/Annotate/Radius -> :dim-radius
        QObject::connect(aDimRadius, &QAction::triggered, this, [] { post_action(":dim-radius"); });
        QAction *aDimDiameter = annotate->addAction("&Diameter");   // menu/Annotate/Diameter -> :dim-diameter
        QObject::connect(aDimDiameter, &QAction::triggered, this, [] { post_action(":dim-diameter"); });
        QAction *aDimOrdinate = annotate->addAction("&Ordinate");   // menu/Annotate/Ordinate -> :dim-ordinate
        QObject::connect(aDimOrdinate, &QAction::triggered, this, [] { post_action(":dim-ordinate"); });
        QAction *aDimCenter = annotate->addAction("&Center Mark");  // menu/Annotate/Center -> :dim-center
        QObject::connect(aDimCenter, &QAction::triggered, this, [] { post_action(":dim-center"); });
        QAction *aLeader = annotate->addAction("Lea&der");          // menu/Annotate/Leader -> :leader
        QObject::connect(aLeader, &QAction::triggered, this, [] { post_action(":leader"); });
        QAction *aQLeader = annotate->addAction("&Quick Leader");   // menu/Annotate/QLeader -> :qleader
        QObject::connect(aQLeader, &QAction::triggered, this, [] { post_action(":qleader"); });
        QAction *aMLeader = annotate->addAction("&Multileader");     // menu/Annotate/MLeader -> :mleader
        QObject::connect(aMLeader, &QAction::triggered, this, [] { post_action(":mleader"); });
        QMenu *view = mb->addMenu("&View");
        QAction *aZoom = view->addAction("Zoom &Extents");       // view only: not bound
        // No bare-'e' shortcut: letters go to the command line (Alt+E via the menu
        // accelerator, the ribbon button, and the ZOOM command still reach it).
        QObject::connect(aZoom, &QAction::triggered, this, [this] { canvas->zoomExtents(); });
        QMenu *settings = mb->addMenu("&Settings");
        QAction *aSysvar = settings->addAction("Set &Sysvar...");  // dialog/set-sysvar -> :set-sysvar
        QObject::connect(aSysvar, &QAction::triggered, this, [this] { openSetSysvarDialog(); });
        lay->setMenuBar(mb);
    }
    // The RIBBON: a toolbar of the same registered actions, a second GUI surface
    // over the one action layer. Each model-mutating button posts the SAME
    // (cadgui-invoke-action ...) form as its menu twin (its "ribbon/..." binding
    // is declared Lisp-side and guard-checked); Zoom Extents is view-only.
    void buildRibbon(QVBoxLayout *lay) {
        auto *tb = new QToolBar("Ribbon", this);
        QAction *rNew = tb->addAction("New");          // ribbon/File/New -> :new-drawing
        QObject::connect(rNew, &QAction::triggered, this, [] { post_action(":new-drawing"); });
        tb->addSeparator();
        QAction *rLine = tb->addAction("Line");        // ribbon/Draw/Line -> :draw-line
        QObject::connect(rLine, &QAction::triggered, this, [] { post_action(":draw-line"); });
        QAction *rLines = tb->addAction("Lines");      // ribbon/Draw/Lines -> :draw-lines
        QObject::connect(rLines, &QAction::triggered, this, [] { post_action(":draw-lines"); });
        QAction *rCircle = tb->addAction("Circle");    // ribbon/Draw/Circle -> :draw-circle
        QObject::connect(rCircle, &QAction::triggered, this, [] { post_action(":draw-circle"); });
        QAction *rArc = tb->addAction("Arc");          // ribbon/Draw/Arc -> :draw-arc
        QObject::connect(rArc, &QAction::triggered, this, [] { post_action(":draw-arc"); });
        QAction *rRect = tb->addAction("Rect");        // ribbon/Draw/Rectangle -> :draw-rectangle
        QObject::connect(rRect, &QAction::triggered, this, [] { post_action(":draw-rectangle"); });
        QAction *rPoly = tb->addAction("Polygon");     // ribbon/Draw/Polygon -> :draw-polygon
        QObject::connect(rPoly, &QAction::triggered, this, [] { post_action(":draw-polygon"); });
        QAction *rEllipse = tb->addAction("Ellipse");  // ribbon/Draw/Ellipse -> :draw-ellipse
        QObject::connect(rEllipse, &QAction::triggered, this, [] { post_action(":draw-ellipse"); });
        QAction *rPoint = tb->addAction("Point");      // ribbon/Draw/Point -> :draw-point
        QObject::connect(rPoint, &QAction::triggered, this, [] { post_action(":draw-point"); });
        QAction *rSpline = tb->addAction("Spline");    // ribbon/Draw/Spline -> :draw-spline
        QObject::connect(rSpline, &QAction::triggered, this, [] { post_action(":draw-spline"); });
        QAction *rDonut = tb->addAction("Donut");      // ribbon/Draw/Donut -> :draw-donut
        QObject::connect(rDonut, &QAction::triggered, this, [] { post_action(":draw-donut"); });
        QAction *rPolyline = tb->addAction("Polyline");// ribbon/Draw/Polyline -> :draw-polyline
        QObject::connect(rPolyline, &QAction::triggered, this, [] { post_action(":draw-polyline"); });
        QAction *rSolid = tb->addAction("Solid");      // ribbon/Draw/Solid -> :draw-solid
        QObject::connect(rSolid, &QAction::triggered, this, [] { post_action(":draw-solid"); });
        QAction *rMline = tb->addAction("Multiline");  // ribbon/Draw/Multiline -> :draw-mline
        QObject::connect(rMline, &QAction::triggered, this, [] { post_action(":draw-mline"); });
        QAction *rHatch = tb->addAction("Hatch");      // ribbon/Draw/Hatch -> :hatch
        QObject::connect(rHatch, &QAction::triggered, this, [] { post_action(":hatch"); });
        QAction *rBoundary = tb->addAction("Boundary");// ribbon/Draw/Boundary -> :boundary
        QObject::connect(rBoundary, &QAction::triggered, this, [] { post_action(":boundary"); });
        QAction *rHatchEdit = tb->addAction("Hatch Edit"); // ribbon/Draw/HatchEdit -> :hatchedit
        QObject::connect(rHatchEdit, &QAction::triggered, this, [] { post_action(":hatchedit"); });
        QAction *rCircleDlg = tb->addAction("Circle...");  // dialog/add-circle
        QObject::connect(rCircleDlg, &QAction::triggered, this, [this] { openAddCircleDialog(); });
        tb->addSeparator();
        QAction *rGrip = tb->addAction("Grip Stretch");    // ribbon/Modify/Grip Stretch -> :grip-stretch
        QObject::connect(rGrip, &QAction::triggered, this, [] { post_action(":grip-stretch"); });
        QAction *rMove = tb->addAction("Move");            // ribbon/Modify/Move -> :move
        QObject::connect(rMove, &QAction::triggered, this, [] { post_action(":move"); });
        QAction *rErase = tb->addAction("Erase");          // ribbon/Modify/Erase -> :erase
        QObject::connect(rErase, &QAction::triggered, this, [] { post_action(":erase"); });
        QAction *rCopy = tb->addAction("Copy");            // ribbon/Modify/Copy -> :copy
        QObject::connect(rCopy, &QAction::triggered, this, [] { post_action(":copy"); });
        QAction *rRotate = tb->addAction("Rotate");        // ribbon/Modify/Rotate -> :rotate
        QObject::connect(rRotate, &QAction::triggered, this, [] { post_action(":rotate"); });
        QAction *rScale = tb->addAction("Scale");          // ribbon/Modify/Scale -> :scale
        QObject::connect(rScale, &QAction::triggered, this, [] { post_action(":scale"); });
        QAction *rMirror = tb->addAction("Mirror");        // ribbon/Modify/Mirror -> :mirror
        QObject::connect(rMirror, &QAction::triggered, this, [] { post_action(":mirror"); });
        QAction *rOffset = tb->addAction("Offset");        // ribbon/Modify/Offset -> :offset
        QObject::connect(rOffset, &QAction::triggered, this, [] { post_action(":offset"); });
        QAction *rExplode = tb->addAction("Explode");      // ribbon/Modify/Explode -> :explode
        QObject::connect(rExplode, &QAction::triggered, this, [] { post_action(":explode"); });
        QAction *rBreak = tb->addAction("Break");          // ribbon/Modify/Break -> :break
        QObject::connect(rBreak, &QAction::triggered, this, [] { post_action(":break"); });
        QAction *rFillet = tb->addAction("Fillet");        // ribbon/Modify/Fillet -> :fillet
        QObject::connect(rFillet, &QAction::triggered, this, [] { post_action(":fillet"); });
        QAction *rChamfer = tb->addAction("Chamfer");      // ribbon/Modify/Chamfer -> :chamfer
        QObject::connect(rChamfer, &QAction::triggered, this, [] { post_action(":chamfer"); });
        QAction *rStretch = tb->addAction("Stretch");      // ribbon/Modify/Stretch -> :stretch
        QObject::connect(rStretch, &QAction::triggered, this, [] { post_action(":stretch"); });
        QAction *rLengthen = tb->addAction("Lengthen");    // ribbon/Modify/Lengthen -> :lengthen
        QObject::connect(rLengthen, &QAction::triggered, this, [] { post_action(":lengthen"); });
        QAction *rMatch = tb->addAction("Match");          // ribbon/Modify/MatchProp -> :matchprop
        QObject::connect(rMatch, &QAction::triggered, this, [] { post_action(":matchprop"); });
        QAction *rTrim = tb->addAction("Trim");            // ribbon/Modify/Trim -> :trim
        QObject::connect(rTrim, &QAction::triggered, this, [] { post_action(":trim"); });
        QAction *rExtend = tb->addAction("Extend");        // ribbon/Modify/Extend -> :extend
        QObject::connect(rExtend, &QAction::triggered, this, [] { post_action(":extend"); });
        QAction *rArrayR = tb->addAction("Array");         // ribbon/Modify/ArrayRect -> :array-rect
        QObject::connect(rArrayR, &QAction::triggered, this, [] { post_action(":array-rect"); });
        QAction *rArrayP = tb->addAction("Polar");         // ribbon/Modify/ArrayPolar -> :array-polar
        QObject::connect(rArrayP, &QAction::triggered, this, [] { post_action(":array-polar"); });
        QAction *rArray3 = tb->addAction("3D Array");      // ribbon/Modify/Array3D -> :array-3d
        QObject::connect(rArray3, &QAction::triggered, this, [] { post_action(":array-3d"); });
        QAction *rAlign = tb->addAction("Align");          // ribbon/Modify/Align -> :align
        QObject::connect(rAlign, &QAction::triggered, this, [] { post_action(":align"); });
        QAction *rOverkill = tb->addAction("Overkill");    // ribbon/Modify/Overkill -> :overkill
        QObject::connect(rOverkill, &QAction::triggered, this, [] { post_action(":overkill"); });
        QAction *rXplode = tb->addAction("Xplode");        // ribbon/Modify/Xplode -> :xplode
        QObject::connect(rXplode, &QAction::triggered, this, [] { post_action(":xplode"); });
        QAction *rRotate3d = tb->addAction("3D Rotate");   // ribbon/Modify/Rotate3D -> :rotate3d
        QObject::connect(rRotate3d, &QAction::triggered, this, [] { post_action(":rotate3d"); });
        QAction *rChProp = tb->addAction("Props");         // ribbon/Modify/ChProp -> :chprop
        QObject::connect(rChProp, &QAction::triggered, this, [] { post_action(":chprop"); });
        QAction *rChange = tb->addAction("Change");        // ribbon/Modify/Change -> :change
        QObject::connect(rChange, &QAction::triggered, this, [] { post_action(":change"); });
        QAction *rFlatten = tb->addAction("Flatten");      // ribbon/Modify/Flatten -> :flatten
        QObject::connect(rFlatten, &QAction::triggered, this, [] { post_action(":flatten"); });
        QAction *rArrayPath = tb->addAction("Path Array"); // ribbon/Modify/ArrayPath -> :array-path
        QObject::connect(rArrayPath, &QAction::triggered, this, [] { post_action(":array-path"); });
        QAction *rJoin = tb->addAction("Join");            // ribbon/Modify/Join -> :join
        QObject::connect(rJoin, &QAction::triggered, this, [] { post_action(":join"); });
        QAction *rDivide = tb->addAction("Divide");        // ribbon/Modify/Divide -> :divide
        QObject::connect(rDivide, &QAction::triggered, this, [] { post_action(":divide"); });
        QAction *rMeasure = tb->addAction("Measure");      // ribbon/Modify/Measure -> :measure
        QObject::connect(rMeasure, &QAction::triggered, this, [] { post_action(":measure"); });
        QAction *rSetbl = tb->addAction("ByLayer");        // ribbon/Modify/SetByLayer -> :setbylayer
        QObject::connect(rSetbl, &QAction::triggered, this, [] { post_action(":setbylayer"); });
        QAction *rAddSel = tb->addAction("AddSel");        // ribbon/Modify/AddSelected -> :add-selected
        QObject::connect(rAddSel, &QAction::triggered, this, [] { post_action(":add-selected"); });
        QAction *rPEdit = tb->addAction("PEdit");          // ribbon/Modify/PEdit -> :pedit
        QObject::connect(rPEdit, &QAction::triggered, this, [] { post_action(":pedit"); });
        QAction *rCvt = tb->addAction("Convert");          // ribbon/Modify/ConvertPoly -> :convertpoly
        QObject::connect(rCvt, &QAction::triggered, this, [] { post_action(":convertpoly"); });
        tb->addSeparator();
        QAction *rText = tb->addAction("Text");            // ribbon/Annotate/Text -> :draw-text
        QObject::connect(rText, &QAction::triggered, this, [] { post_action(":draw-text"); });
        QAction *rMText = tb->addAction("MText");          // ribbon/Annotate/MText -> :draw-mtext
        QObject::connect(rMText, &QAction::triggered, this, [] { post_action(":draw-mtext"); });
        QAction *rDimLinear = tb->addAction("Linear");     // ribbon/Annotate/Linear -> :dim-linear
        QObject::connect(rDimLinear, &QAction::triggered, this, [] { post_action(":dim-linear"); });
        QAction *rDimAligned = tb->addAction("Aligned");   // ribbon/Annotate/Aligned -> :dim-aligned
        QObject::connect(rDimAligned, &QAction::triggered, this, [] { post_action(":dim-aligned"); });
        QAction *rDimAngular = tb->addAction("Angular");   // ribbon/Annotate/Angular -> :dim-angular
        QObject::connect(rDimAngular, &QAction::triggered, this, [] { post_action(":dim-angular"); });
        QAction *rDimRadius = tb->addAction("Radius");     // ribbon/Annotate/Radius -> :dim-radius
        QObject::connect(rDimRadius, &QAction::triggered, this, [] { post_action(":dim-radius"); });
        QAction *rDimDiameter = tb->addAction("Diameter"); // ribbon/Annotate/Diameter -> :dim-diameter
        QObject::connect(rDimDiameter, &QAction::triggered, this, [] { post_action(":dim-diameter"); });
        QAction *rDimOrdinate = tb->addAction("Ordinate"); // ribbon/Annotate/Ordinate -> :dim-ordinate
        QObject::connect(rDimOrdinate, &QAction::triggered, this, [] { post_action(":dim-ordinate"); });
        QAction *rDimCenter = tb->addAction("Center Mark");// ribbon/Annotate/Center -> :dim-center
        QObject::connect(rDimCenter, &QAction::triggered, this, [] { post_action(":dim-center"); });
        QAction *rLeader = tb->addAction("Leader");        // ribbon/Annotate/Leader -> :leader
        QObject::connect(rLeader, &QAction::triggered, this, [] { post_action(":leader"); });
        QAction *rQLeader = tb->addAction("Quick Leader"); // ribbon/Annotate/QLeader -> :qleader
        QObject::connect(rQLeader, &QAction::triggered, this, [] { post_action(":qleader"); });
        QAction *rMLeader = tb->addAction("Multileader");  // ribbon/Annotate/MLeader -> :mleader
        QObject::connect(rMLeader, &QAction::triggered, this, [] { post_action(":mleader"); });
        tb->addSeparator();
        QAction *rSysvar = tb->addAction("Sysvar...");     // dialog/set-sysvar -> :set-sysvar
        QObject::connect(rSysvar, &QAction::triggered, this, [this] { openSetSysvarDialog(); });
        tb->addSeparator();
        QAction *rZoom = tb->addAction("Zoom Extents");    // view only: not bound
        QObject::connect(rZoom, &QAction::triggered, this, [this] { canvas->zoomExtents(); });
        lay->addWidget(tb, 0);
    }
    // The DIALOG surface: a typed parameter form (centre X/Y + radius) that submits
    // the :add-circle action. The OK button does NOT touch the model directly: it
    // posts (cadgui-submit-dialog :add-circle-dialog (list X Y R)) to the runner,
    // which routes through cadgui-invoke-action -- so the dialog stays inside the
    // one-entry-point invariant (its "dialog/add-circle" binding is guard-checked).
    void openAddCircleDialog() {
        QDialog dlg(this);
        dlg.setWindowTitle("Add Circle");
        auto *form = new QFormLayout(&dlg);
        auto *ex = new QLineEdit("0"); auto *ey = new QLineEdit("0"); auto *er = new QLineEdit("5");
        form->addRow("Centre X", ex);
        form->addRow("Centre Y", ey);
        form->addRow("Radius", er);
        auto *bb = new QDialogButtonBox(QDialogButtonBox::Ok | QDialogButtonBox::Cancel, &dlg);
        form->addRow(bb);
        QObject::connect(bb, &QDialogButtonBox::accepted, &dlg, &QDialog::accept);
        QObject::connect(bb, &QDialogButtonBox::rejected, &dlg, &QDialog::reject);
        if (dlg.exec() != QDialog::Accepted) return;
        bool okx = false, oky = false, okr = false;
        double x = ex->text().toDouble(&okx), y = ey->text().toDouble(&oky), r = er->text().toDouble(&okr);
        if (!(okx && oky && okr)) { gui_log("add-circle dialog: non-numeric field ignored"); return; }
        char buf[200];
        std::snprintf(buf, sizeof buf,
            "(clautolisp.cadgui:cadgui-submit-dialog :add-circle-dialog (list %.10g %.10g %.10g))",
            x, y, r);
        g_cmdQueue.put(Cmd{false, buf});
    }
    // The Settings > Set Sysvar... dialog: a NAME + VALUE form submitting the
    // :set-sysvar action through cadgui-submit-dialog -> cadgui-invoke-action (its
    // "dialog/set-sysvar" binding is guard-checked). The OK button mutates no state
    // directly; it posts the submit form to the runner. Both fields are strings
    // (host-setvar coerces the value to the sysvar's kind).
    void openSetSysvarDialog() {
        QDialog dlg(this);
        dlg.setWindowTitle("Set Sysvar");
        auto *form = new QFormLayout(&dlg);
        auto *en = new QLineEdit("USERS1"); auto *ev = new QLineEdit("");
        form->addRow("Name", en);
        form->addRow("Value", ev);
        auto *bb = new QDialogButtonBox(QDialogButtonBox::Ok | QDialogButtonBox::Cancel, &dlg);
        form->addRow(bb);
        QObject::connect(bb, &QDialogButtonBox::accepted, &dlg, &QDialog::accept);
        QObject::connect(bb, &QDialogButtonBox::rejected, &dlg, &QDialog::reject);
        if (dlg.exec() != QDialog::Accepted) return;
        std::string name = en->text().toStdString(), value = ev->text().toStdString();
        if (name.empty()) { gui_log("set-sysvar dialog: empty name ignored"); return; }
        g_cmdQueue.put(Cmd{false,
            "(clautolisp.cadgui:cadgui-submit-dialog :set-sysvar-dialog (list "
            + lisp_string_literal(name) + " " + lisp_string_literal(value) + "))"});
    }
};

// ---- register the C hooks + start the application-lisp RUNNER thread --------
static void install_runner_hooks() {
    ecl_def_c_function(c_string_to_object("CADGUI-SHELL-AWAIT-INPUT"),
                       (cl_objectfn_fixed)cadgui_shell_await_input, 0);
    ecl_def_c_function(c_string_to_object("CADGUI-SHELL-NEXT-COMMAND"),
                       (cl_objectfn_fixed)cadgui_shell_next_command, 0);
    ecl_def_c_function(c_string_to_object("CADGUI-SHELL-PUBLISH"),
                       (cl_objectfn_fixed)cadgui_shell_publish, 0);
    // getpoint/entsel read the canvas through this hook.
    eval_str("(setf clautolisp.cadgui:*cadgui-input-hook*"
             "      (symbol-function 'cadgui-shell-await-input))");
    // The runner loop (CL-USER so c_string_to_object reads the bare symbols in
    // the CL-USER package): take a queued FORM, READ + EVAL it (may block in
    // getpoint on the point queue), publish a fresh snapshot, repeat until a NIL
    // command. Every queued form is a (clautolisp.cadgui:cadgui-invoke-action ...)
    // call -- the command line and the menu bar both post one (see
    // post_eval_command / post_action) -- so EVERY model mutation in the shell
    // goes through the single action entry point, no direct-eval back-door. The
    // form is fully package-qualified, so read-from-string resolves it whatever
    // *package* the runner thread carries. Publish (re-export + repaint) only
    // when the command changed something visible: the drawing (regen-on-dbmod,
    // via the monotonic drawing-dbtick) OR the selection (an entsel highlights
    // without modifying the model). A pure query redraws nothing.
    eval_str("(defun cadgui-shell-runner ()"
             "  (loop"
             "    (let ((cmd (cadgui-shell-next-command)))"
             "      (when (null cmd) (return))"
             "      (let ((serial (clautolisp.cadgui:cadgui-regen-serial))"
             "            (sel (clautolisp.cadgui:cadgui-selection)))"
             "        (handler-case (eval (read-from-string cmd))"
             "          (error (e) (format *error-output* \"~&cadgui command error: ~a~%\" e)))"
             "        (when (or (/= serial (clautolisp.cadgui:cadgui-regen-serial))"
             "                  (not (equal sel (clautolisp.cadgui:cadgui-selection))))"
             "          (cadgui-shell-publish))))))");
}
static void start_runner() {
    eval_str("(mp:process-run-function \"cadgui-app\" (function cadgui-shell-runner))");
    CTRACE("main: runner started");
}

// ---- main ----------------------------------------------------------------
// Locate the clautolisp subproject root (the directory holding clautolisp.asd)
// for the non-frozen load path. Prefer CADGUI_CLAUTOLISP_DIR; otherwise derive
// it from the executable's own location -- the binary is always at
// <root>/cadgui/shell/cadgui-shell -- so "./cadgui-shell" works from any cwd
// without an env var. Falls back to "." when argv0 cannot be resolved.
static std::string cadgui_clautolisp_root(const char *argv0) {
    const char *env = std::getenv("CADGUI_CLAUTOLISP_DIR");
    if (env && *env) return std::string(env);
    char buf[PATH_MAX];
#ifdef _WIN32
    if (argv0 && _fullpath(buf, argv0, PATH_MAX)) {
        for (char *c = buf; *c; ++c) if (*c == '\\') *c = '/';  // slash-normalise
#else
    if (argv0 && realpath(argv0, buf)) {
#endif
        std::string p(buf);                      // .../cadgui/shell/cadgui-shell
        std::string::size_type slash = p.find_last_of('/');
        if (slash != std::string::npos)
            return p.substr(0, slash) + "/../..";  // .../cadgui/shell -> .../ (root)
    }
    return ".";
}

// Called by the Lisp *debugger-hook* when a condition reaches the debugger.
// Safe on ANY thread, unlike ext:quit: ext:quit / si_quit on a non-main (document)
// thread interrupts the Qt main thread with mp:exit-process while it is mid-paint
// with no Lisp frame to unwind to -> SIGSEGV -> abort (the (quit)-on-a-document
// SIGABRT). So flush stdio and _exit straight to the OS -- the same no-teardown
// path main uses, since the scheduler's document threads are parked, never joined.
extern "C" cl_object cadgui_lisp_fatal(cl_object status) {
    int rc = 70;
    if (ECL_FIXNUMP(status)) rc = (int)ecl_to_fixnum(status);
    std::fflush(nullptr);
    _exit(rc);
    return ECL_NIL;                           // unreachable (_exit does not return)
}

static void boot_ecl_and_load(int argc, char **argv) {
    // Do NOT let ECL trap SIGINT. This is a MULTI-THREADED embedded GUI: ECL's
    // console-interrupt handler delivers an async interrupt to EVERY lisp thread
    // at once, including the document threads blocked in park-mailbox-pop (a
    // with-lock region -- and the live driver now blocks there indefinitely).
    // Unwinding that interrupt from the wrong thread tries to release a lock it
    // does not own ("Attempted to give up lock ... not owned by process"), which
    // then trips "write access to the environment while interrupts were disabled"
    // and segfaults -- the messy crash a terminal C-c produced. For a windowed
    // tool the right behaviour for C-c is to just terminate; leaving SIGINT at
    // its default disposition does exactly that, cleanly. (Quit from the window
    // as usual; this only governs an interrupt from the launching terminal.)
    // Must precede cl_boot. SIGSEGV/SIGFPE trapping stays on (ECL turns those
    // into lisp conditions, which is useful and not the trigger here).
    ecl_set_option(ECL_OPT_TRAP_SIGINT, 0);
    cl_boot(argc, argv);
    eval_str("(progn (ext:set-limit (quote ext:binding-stack) (* 1024 1024 64))"
             "       (ext:set-limit (quote ext:frame-stack) (* 1024 1024))"
             "       (ext:set-limit (quote ext:lisp-stack) (* 1024 1024 64)))");
    // The debugger hook must NOT call ext:quit: it can fire on a document thread
    // (a serious-condition escaping cadgui-document-command-loop), and ext:quit
    // there faults the Qt main thread. Route to cadgui-lisp-fatal, which _exit()s
    // safely from any thread. Register the C entry BEFORE installing the hook.
    ecl_def_c_function(c_string_to_object("CADGUI-LISP-FATAL"),
                       (cl_objectfn_fixed)cadgui_lisp_fatal, 1);
    eval_str("(setf *debugger-hook* (lambda (c h) (declare (ignore h))"
             "  (format *error-output* \"~&cadgui-shell lisp error: ~a~%\" c)"
             "  (finish-output *error-output*)"
             "  (cadgui-lisp-fatal 7)))");
#ifdef CADGUI_USE_LIB
    // Frozen engine: initialize the linked-in monolithic library from C. This
    // runs every module's top-level forms (defpackage/defun/...), exactly as
    // asdf:load-system would, but with no planner and no compile.
    //
    // Create the ASDF/UIOP packages BEFORE init: they are ECL built-ins, NOT in
    // the bundle, yet the bundled cffi/cador objects reference uiop: symbols at
    // init (ecl skill EC9). They must be the SAME ASDF/UIOP the library was
    // COMPILED against -- Quicklisp's 3.3.7.3 (UIOP 3.3.7, which defines
    // UIOP/LAUNCH-PROGRAM &c). The bundled 3.1.8.8 UIOP lacks those sub-packages
    // and init fails "Package UIOP/... has not been created". So load Quicklisp
    // (brings 3.3.7.3); it compiles only ASDF, never clautolisp -- still instant.
    eval_str("(require :asdf)");
    eval_str("(let ((ql (merge-pathnames #P\"quicklisp/setup.lisp\" (user-homedir-pathname))))"
             "  (when (probe-file ql) (load ql)))");
    std::fprintf(stderr, "cadgui-shell: initializing linked-in clautolisp/cadgui ...\n");
    ecl_init_module(NULL, CADGUI_LIB_INIT);
    // The drawing system resolves its DXF template at runtime via
    // asdf:system-relative-pathname :clautolisp/drawing (drawing-template-path,
    // used by cadgui-make-workspace to seed a new document since 2.5.141). The
    // frozen image carries the CODE but no ASDF system REGISTRY, so that lookup
    // throws MISSING-COMPONENT -> make-workspace aborts -> the MDI driver never
    // starts -> every command hangs and nothing draws. Register the system
    // DEFINITIONS (metadata only, no compile/load) from the source .asd so the
    // path resolves. Harmless when the source tree is absent (ignore-errors);
    // drawing-template-path then degrades to an empty drawing on the Lisp side.
    {
        std::string root = cadgui_clautolisp_root(argv[0]);
        std::string f = "(ignore-errors (asdf:load-asd \"" + root + "/clautolisp.asd\"))";
        eval_str(f.c_str());
    }
    std::fprintf(stderr, "cadgui-shell: engine ready (frozen library).\n");
#else
    std::string root = cadgui_clautolisp_root(argv[0]);
    std::string asd = root + "/clautolisp.asd";
    std::fprintf(stderr, "cadgui-shell: clautolisp root = %s\n", root.c_str());
    // ecl skill EC1: (require :asdf) BEFORE loading Quicklisp. (In this
    // environment Quicklisp upgrades ASDF to 3.3.7.3 regardless, but keeping
    // the order is still correct practice.) NOTE: this ECL cannot reuse a WARM
    // fasl cache -- asdf:load-system against a populated cache overflows the C
    // stack in the planner (ASDF/PLAN::STAMP), under BOTH 3.3.7.3 and the
    // bundled 3.1.8.8 (measured). So run.sh clears the cache each run and this
    // embedded boot pays the full compile. To iterate without that cost, use
    // the dev image (build-dev-image.sh); freezing the engine into the shell
    // (monolithic library) is the standing follow-up -- see NOTES-ecl.md.
    eval_str("(require :asdf)");
    eval_str("(let ((ql (merge-pathnames #P\"quicklisp/setup.lisp\" (user-homedir-pathname))))"
             "  (when (probe-file ql) (load ql)))");
    eval_str("(when (find-package :ql) (funcall (read-from-string \"ql:quickload\")"
             "  (list \"babel\" \"trivial-gray-streams\" \"cffi\") :silent t))");
    { std::string f = "(asdf:load-asd \"" + asd + "\")"; eval_str(f.c_str()); }
    std::fprintf(stderr, "cadgui-shell: loading clautolisp/cadgui ...\n");
    eval_str("(handler-case (asdf:load-system \"clautolisp/cadgui\" :verbose nil)"
             "  (error (e) (format *error-output* \"load failed: ~a~%\" e) (ext:quit 1)))");
#endif
}

// ---- the MULTI-WINDOW (MDI) path -----------------------------------------
// Render a document's own prim list to a PNG (one document window's frame).
static bool render_prims_png(const std::vector<Prim> &prims, const std::string &file,
                             int W, int H) {
    View view;
    double x0 = 1e18, y0 = 1e18, x1 = -1e18, y1 = -1e18;
    for (const Prim &pr : prims)
        for (size_t i = 0; i + 1 < pr.pts.size(); i += 2) {
            x0 = std::min(x0, pr.pts[i]);   x1 = std::max(x1, pr.pts[i]);
            y0 = std::min(y0, pr.pts[i+1]); y1 = std::max(y1, pr.pts[i+1]);
        }
    if (x0 > x1) { x0 = 0; y0 = 0; x1 = 1; y1 = 1; }
    view.fit(x0, y0, x1, y1, W, H, 28);
    QPixmap pm(W, H);
    QPainter g(&pm);
    g.setRenderHint(QPainter::Antialiasing, true);
    g.fillRect(0, 0, W, H, QColor(18, 22, 30));
    g.setPen(QPen(QColor(55, 64, 78), 1.0));
    g.drawLine(view.toDev(-1e5, 0), view.toDev(1e5, 0));
    g.drawLine(view.toDev(0, -1e5), view.toDev(0, 1e5));
    for (const Prim &pr : prims) {
        if (pr.kind == "TEXT") { draw_text_prim(g, pr, view.toDev(pr.tx, pr.ty), view.scale); continue; }
        if (pr.kind == "MTEXT") { draw_mtext_prim(g, pr, view); continue; }
        if (pr.kind == "FILL") { draw_fill_prim(g, pr, view); continue; }
        g.setPen(pen_for_prim(pr, view.scale));
        QVector<QPointF> poly;
        for (size_t i = 0; i + 1 < pr.pts.size(); i += 2)
            poly.push_back(view.toDev(pr.pts[i], pr.pts[i+1]));
        if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
        if (poly.size() >= 2) g.drawPolyline(poly.constData(), poly.size());
        else if (poly.size() == 1) g.drawPoint(poly.first());
    }
    g.end();
    return pm.save(QString::fromStdString(file), "PNG");
}

// A 2-document workspace, launched and parked, with a Lisp DRIVER THREAD running
// the multiplexing driver. Each document runs cadgui-document-command-loop: it
// reads a TYPED AutoLISP command from its input and evaluates it IN ITS OWN
// scheduler context -- so the command's getpoints park and resume from that
// document's canvas, exactly as the live window drives it. Read in CL-USER so
// the bare symbols resolve there.
static const char *MDI_SETUP =
  "(progn"
  "  (defparameter *mdi-ws* (clautolisp.cadgui:cadgui-make-workspace))"
  "  (defparameter *mdi-da* (clautolisp.cadgui:cadgui-open-document *mdi-ws* :a"
  "                           (function clautolisp.cadgui:cadgui-document-command-loop)))"
  "  (defparameter *mdi-db* (clautolisp.cadgui:cadgui-open-document *mdi-ws* :b"
  "                           (function clautolisp.cadgui:cadgui-document-command-loop)))"
  "  (clautolisp.cadgui:cadgui-workspace-launch *mdi-ws* *mdi-da*)"
  "  (format *error-output* \"~&mdi: a launched, step=~a~%\" (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws*))"
  "  (clautolisp.cadgui:cadgui-workspace-launch *mdi-ws* *mdi-db*)"
  "  (format *error-output* \"~&mdi: b launched, step=~a~%\" (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws*))"
  "  (finish-output *error-output*)"
  "  (mp:process-run-function \"mdi-driver\""
  "    (lambda () (loop (let ((ev (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws* 3)))"
  "                       (format *error-output* \"~&mdi-driver: ~a~%\" ev) (finish-output *error-output*)"
  "                       (when (eq ev :timeout) (return)))))))";

// --mdidemo PREFIX: open two document windows on ONE workspace, drive them from
// the Qt main thread with OUT-OF-ORDER input (document B fed before A) through
// cadgui-doc-feed, let the Lisp driver thread + the two document context threads
// run, and render each document's OWN scene to PREFIX-a.png / PREFIX-b.png. The
// GUI realization of the multiplexing driver, headless.
static int run_mdi_demo(const std::string &prefix) {
    qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("offscreen"));
    eval_str(MDI_SETUP);                          // workspace + 2 docs + driver thread
    int argc0 = 0; QApplication app(argc0, nullptr);

    // Each window TYPES a LINE command, then clicks two points; document B is fed
    // FIRST (out of order). The driver's per-document queue absorbs input that
    // arrives before a document parks, and :eof ends each document's loop.
    static const char *feeds[] = {
        "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* *mdi-db* \"(command \\\"LINE\\\" (getpoint) (getpoint) \\\"\\\")\")",
        "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* *mdi-da* \"(command \\\"LINE\\\" (getpoint) (getpoint) \\\"\\\")\")",
        "(clautolisp.cadgui:cadgui-doc-feed-point *mdi-ws* *mdi-db* 0.0 0.0)",
        "(clautolisp.cadgui:cadgui-doc-feed-point *mdi-ws* *mdi-db* 9.0 9.0)",
        "(clautolisp.cadgui:cadgui-doc-feed-point *mdi-ws* *mdi-da* 0.0 0.0)",
        "(clautolisp.cadgui:cadgui-doc-feed-point *mdi-ws* *mdi-da* 5.0 5.0)",
        "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* *mdi-db* :eof)",
        "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* *mdi-da* :eof)" };
    static const int nfeeds = 8;
    static int fed = 0;
    QTimer feeder;
    QObject::connect(&feeder, &QTimer::timeout, &app, [] {
        if (fed < nfeeds) {
            std::fprintf(stderr, "mdi-feed %d\n", fed); std::fflush(stderr);
            eval_str(feeds[fed++]);               // on the Qt main thread
        }
    });
    feeder.start(20);

    QTimer watchdog; int ticks = 0;
    QObject::connect(&watchdog, &QTimer::timeout, &app, [&] {
        bool done = (fed >= nfeeds) &&
            (eval_str("(if (clautolisp.cadgui:cadgui-workspace-all-finished-p *mdi-ws*) t nil)")
             != ECL_NIL);
        if (done || ++ticks > 500) {
            // Both document threads are finished -> pulling their models is race-free.
            std::vector<Prim> a = pull_prims("(clautolisp.cadgui:cadgui-doc-display-list *mdi-da*)");
            std::vector<Prim> b = pull_prims("(clautolisp.cadgui:cadgui-doc-display-list *mdi-db*)");
            bool oka = render_prims_png(a, prefix + "-a.png", 360, 360);
            bool okb = render_prims_png(b, prefix + "-b.png", 360, 360);
            std::fprintf(stderr, "cadgui-shell: --mdidemo done=%d; doc A %zu prims, doc B %zu prims; "
                         "saved %s\n", done ? 1 : 0, a.size(), b.size(), (oka && okb) ? "OK" : "FAIL");
            app.exit((done && oka && okb && a.size() == 1 && b.size() == 1) ? 0 : 1);
        }
    });
    watchdog.start(15);
    return app.exec();
}

// ======================= the LIVE multi-window (MDI) app ===================
// Real per-document windows: each a canvas + a command line, painting from its
// OWN mutex-guarded snapshot that the document's thread publishes after each
// command (so the paint is race-free). A Lisp driver thread multiplexes; the Qt
// main thread owns the windows and routes a command line / a canvas click to
// that document via cadgui-doc-feed. Headless (--mdi PREFIX) it drives synthetic
// commands + points and grabs each window; on a display (no PREFIX) it is live.

struct DocView {
    std::mutex mutex;
    std::vector<Prim> prims;
    std::vector<Prim> selected;              // the document's entsel highlight (B3)
    std::vector<Grip> grips;                 // the selection's grips, drawn as handles (B3)
    std::vector<Grip> snaps;                 // object-snap candidates (TYPE X Y) (slice 3d)
    QWidget *canvas = nullptr;               // the MdiCanvas (a QWidget) to repaint
    int idx = 0;
};
static std::vector<DocView*> g_mdidocs;
// Per-document "awaiting a point" flag, set from the driver thread via
// cadgui-gui-await and read by MdiCanvas::paintEvent to show a crosshair +
// prompt. An atomic so the GUI thread never has to call Lisp to learn the state.
static std::atomic<bool> g_docAwait[16];
// True while a submitted command is still running in document i (set when the
// command line / a typed form is submitted, cleared by the after-command
// publish). Gates the getpoint crosshair so it shows only during a command's
// point request, not at the idle top-level command prompt.
static std::atomic<bool> g_docInCommand[16];
// Number of after-command publishes per document -- one per command the
// document's command loop ran. Read by the headless self-tests to detect a
// command that should not have run (e.g. a stray click evaluated as a command).
static std::atomic<int> g_docPublishes[16];
// True when document i's pending read is the object-selection discriminator
// (:string): the canvas feeds a GESTURE (click pick / window-crossing box) rather
// than a point. Set from the driver thread alongside g_docAwait (cadgui-gui-await).
static std::atomic<bool> g_docSelecting[16];
// Document i's current interactive prompt text, the command's real prompt
// threaded from cador's get* via cadgui-gui-await -- shown in the in-canvas
// "dynamic input" box near the cursor (slice 3e). Written from the driver
// thread under g_docPromptMutex, read by paintEvent on the Qt thread.
static std::string g_docPrompt[16];
static std::mutex g_docPromptMutex;
// Document i's DYNMODE sysvar value (the dynamic-input bit mask), published by
// the driver so paintEvent need not evaluate Lisp: bit 1 = pointer input (the
// floating prompt box), bit 2 = dimensional input. 0 disables dynamic input and
// the canvas falls back to the top-left prompt. Default DYNMODE is 3.
static std::atomic<int> g_docDynmode[16];

// True when document IDX is asking for a POINT: parked for input (g_docAwait)
// WHILE a submitted command runs (g_docInCommand). Both a getpoint and the
// idle top-level command prompt park on the same per-document input channel,
// so g_docAwait alone cannot tell them apart -- a click fed at the idle prompt
// was read as the next COMMAND LINE and its "x,y" text evaluated as AutoLISP
// (cadgui-mdi-click-at-prompt-runs-as-command). This is exactly the condition
// under which the canvas shows the "specify point:" crosshair, so a click is
// accepted only when the user can see that a point is wanted.
static bool doc_wants_point(int idx) {
    return idx >= 0 && idx < 16 && g_docAwait[idx].load() && g_docInCommand[idx].load();
}
// True when document IDX's pending read (while a command runs) is a selection
// discriminator -- the canvas feeds a click/box gesture, not a point.
static bool doc_wants_select(int idx) {
    return doc_wants_point(idx) && g_docSelecting[idx].load();
}

// Dynamic document windows. g_mdidocs and g_mdiwins are PRE-SIZED to 16 nullptr
// slots at startup and never resized, so the driver thread may read a slot while
// the Qt thread assigns another with no vector-structure race (only index i <
// g_mdi_nwins, set by the Qt thread before it posts the open request, is ever
// read for i). g_mdi_nwins is the high-water count of windows ever opened (never
// decremented -- a closed slot is retired, not reused), kept in lock-step with
// the Lisp *mdi-ndocs*. Both counters live on their own thread: g_mdi_nwins is
// touched only by the Qt thread, *mdi-ndocs* only by the driver thread.
static const int CADGUI_MDI_MAX = 16;
class DocWindow;                                  // defined below
static std::vector<DocWindow*> g_mdiwins;
static int g_mdi_nwins = 0;
static void cadgui_mdi_new_document();            // open a new document window (Qt thread)
static void cadgui_mdi_close_document(int idx);   // close a document window (Qt thread)
// Update document IDX's own command-prompt line (the per-window prompt surface --
// so each MDI document shows ITS prompt at ITS command line, not only the generic
// in-canvas text or the shared trace console). Thread-safe: may be called from the
// driver thread; it posts a queued set-text to the Qt main thread. Defined after
// DocWindow (which owns the label). TEXT empty clears the line.
static void doc_set_prompt_line(int idx, const QString &text);

// Called FROM the document's own thread (cadgui-document-command-loop's
// after-command hook) -> pulls this document's model on the thread that owns it
// (race-free) into the snapshot, then asks the Qt main thread to repaint.
static cl_object cadgui_mdi_publish(cl_object idx_obj) {
    int idx = (int)ecl_to_fixnum(idx_obj);
    if (idx < 0 || idx >= (int)g_mdidocs.size()) return ECL_NIL;
    DocView *dv = g_mdidocs[idx];
    if (!dv) return ECL_NIL;                      // slot not opened yet / retired
    char form[160];
    std::snprintf(form, sizeof form,
                  "(clautolisp.cadgui:cadgui-doc-display-list (aref *mdi-docs* %d))", idx);
    std::vector<Prim> prims = pull_prims(form);
    // The document's current pick: highlight geometry + its grips (B3).
    std::snprintf(form, sizeof form,
                  "(clautolisp.cadgui:cadgui-doc-selection-geometry (aref *mdi-docs* %d))", idx);
    std::vector<Prim> selected = pull_prims(form);
    std::snprintf(form, sizeof form,
                  "(clautolisp.cadgui:cadgui-doc-grip-points (aref *mdi-docs* %d))", idx);
    std::vector<Grip> grips = pull_grips(form);
    // Object-snap candidates for the whole document (slice 3d): the canvas snaps
    // the cursor to the nearest while a point is being picked.
    std::snprintf(form, sizeof form,
                  "(clautolisp.cadgui:cadgui-doc-snap-points (aref *mdi-docs* %d))", idx);
    std::vector<Grip> snaps = pull_grips(form);
    gui_log("doc " + std::to_string(idx) + " publish: " + std::to_string(prims.size()) + " prims");
    if (idx >= 0 && idx < 16) {
        g_docInCommand[idx].store(false);         // command finished -> drop crosshair
        g_docPublishes[idx]++;
    }
    { std::lock_guard<std::mutex> g(dv->mutex); dv->prims = std::move(prims);
      dv->selected = std::move(selected); dv->grips = std::move(grips);
      dv->snaps = std::move(snaps); }
    if (dv->canvas)
        QMetaObject::invokeMethod(dv->canvas, [dv] { if (dv->canvas) dv->canvas->update(); },
                                  Qt::QueuedConnection);
    return ECL_NIL;
}

// Called FROM the Lisp driver thread after each drive-step: records whether
// document idx is currently awaiting a point, and (on a change) nudges that
// document's canvas to repaint so the crosshair + "specify point:" prompt
// appear or disappear. GUI-thread-safe -- touches only an atomic and posts a
// queued repaint; it never evaluates Lisp from the Qt thread.
static cl_object cadgui_gui_await(cl_object idx_obj, cl_object on_obj, cl_object sel_obj,
                                  cl_object prompt_obj) {
    int idx = (int)ecl_to_fixnum(idx_obj);
    if (idx < 0 || idx >= 16) return ECL_NIL;
    bool on  = (on_obj != ECL_NIL);
    // SEL: the parked read is the object-selection discriminator (:string) -- the
    // canvas feeds a gesture (click or window/crossing box) instead of a point.
    g_docSelecting[idx].store(sel_obj != ECL_NIL);
    // Pull (or clear) this document's pending-element preview (B1). Called from the
    // driver thread -- a CL-owning thread -- just as the document parks at the
    // getpoint whose form set *cadgui-preview*, so the re-entrant eval is safe.
    // Each document has its OWN namespace, so read through THIS document's context
    // (pull_doc_preview) -- the driver thread's default context would read the
    // global unbound and the ghost would never show.
    storeDocPreview(idx, on ? pull_doc_preview(idx) : PreviewSpec());
    bool was = g_docAwait[idx].exchange(on);
    if (was != on && idx < (int)g_mdidocs.size() && g_mdidocs[idx] && g_mdidocs[idx]->canvas) {
        QWidget *c = g_mdidocs[idx]->canvas;
        QMetaObject::invokeMethod(c, [c] { if (c) c->update(); }, Qt::QueuedConnection);
    }
    // Mirror the pick prompt onto THIS document's own command-prompt line so the
    // prompt is visible at the document (not only as in-canvas text). PROMPT is the
    // read's command-specific BricsCAD-style text, threaded from cador's get* via
    // the park META / pending-requests (slice 5); when a read supplies none, fall
    // back to the generic "select objects:" / "specify point:". Cleared at read end.
    std::string promptText = lisp_string(prompt_obj);
    doc_set_prompt_line(idx, on ? (!promptText.empty()
                                     ? QString::fromUtf8(promptText.c_str())
                                     : (g_docSelecting[idx].load() ? QStringLiteral("select objects:")
                                                                   : QStringLiteral("specify point:")))
                                 : QString());
    // Publish the prompt text and the DYNMODE mask for the in-canvas dynamic-input
    // box (slice 3e). This runs on the driver thread (a CL-owning thread, as the
    // pull_doc_preview above shows), so reading the sysvar via eval is safe here --
    // paintEvent then needs no Lisp to draw the box.
    { std::lock_guard<std::mutex> lk(g_docPromptMutex); g_docPrompt[idx] = on ? promptText : std::string(); }
    if (on) {
        char dform[96];
        std::snprintf(dform, sizeof dform,
                      "(clautolisp.cadgui:cadgui-doc-dynmode (aref *mdi-docs* %d))", idx);
        cl_object dyn = eval_str(dform);
        g_docDynmode[idx].store(ECL_FIXNUMP(dyn) ? (int)ecl_to_fixnum(dyn) : 3);
    }
    return ECL_NIL;
}

// --- QUIT / EXIT command termination request (slice 3) --------------------------
// The QUIT / EXIT cador command calls host-request-exit, which (via the installed
// *cador-exit-hook*) calls this C function. It runs on the DOCUMENT thread, so it
// must NOT exit the process here (that faults the Qt main thread -- see
// cadgui-no-exit-off-main-thread); it POSTS QApplication::quit() to the Qt main
// thread, exactly as the menu Quit action does. g_exitRequests counts the fires
// (so the headless self-test can observe the request reached C), and
// g_suppressRealQuit lets that test exercise the full chain without ending the
// event loop before it can assert.
static std::atomic<int>  g_exitRequests{0};
static std::atomic<bool> g_suppressRealQuit{false};
// Takes the SAVE disposition (a keyword / nil), currently unused -- the save-on-quit
// semantics are slice 4. A one-argument fixed C function (nargs 1), like
// cadgui_lisp_fatal: a zero-arg ecl_def_c_function does not dispatch on this ECL.
extern "C" cl_object cadgui_request_exit(cl_object save) {
    (void)save;
    g_exitRequests++;
    if (!g_suppressRealQuit.load())
        QMetaObject::invokeMethod(qApp, [] { QApplication::quit(); }, Qt::QueuedConnection);
    return ECL_NIL;
}

// --- Modal get-family dialogs (slice 4b) ----------------------------------------
// When a document parks at a get-family read that cador marked for a GUI dialog
// (host-getkword with keywords + CMDDIA on; the untitled save-as getstring +
// FILEDIA on; and NOT a dash-projected "-QUIT"), the driver loop calls
// cadgui-request-dialog instead of the normal in-canvas await. It runs on the
// DRIVER thread (a CL-owning thread) and must not itself open a widget there, so
// it POSTS a QMessageBox / QFileDialog to the Qt main thread (the feedPoint
// pattern: GUI built + answer fed, all on the Qt thread). The chosen answer is a
// LINE fed back through this document's input channel exactly as a typed answer
// would be: "Yes" / "No" / "Cancel" for a keyword, the path for a file, or "" on
// cancel -- cador's host-getkword / host-getstring then parse it unchanged.
//
// g_docDialogPending gates re-posting: the driver re-polls pending-requests every
// step while the document stays parked, so a dialog is posted only on the nil->set
// transition and the flag is cleared by the Qt-thread handler once the answer is
// fed (so the NEXT parked read -- e.g. the quit prompt for the next modified
// document -- posts its own dialog). g_mdiHeadless suppresses real dialogs under
// the offscreen self-tests, which pre-feed their answers instead.
static std::atomic<bool> g_docDialogPending[16];
static std::atomic<bool> g_mdiHeadless{false};
// Counts how often the driver loop reached the get-family dialog branch (a
// parked read cador marked :dialog). Incremented before the headless early-out,
// so the offscreen self-test can assert the branch was taken even though it
// opens no real modal.
static std::atomic<int> g_dialogRequests{0};

// Escape S for embedding inside a Lisp double-quoted string literal (\\ and ").
static std::string lisp_escape(const std::string &s) {
    std::string out;
    out.reserve(s.size() + 8);
    for (char c : s) {
        if (c == '\\' || c == '"') out.push_back('\\');
        out.push_back(c);
    }
    return out;
}

// Feed ANSWER as document IDX's next input line, from the Qt main thread.
static void cadgui_feed_line(int idx, const std::string &answer) {
    std::string form = "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* (aref *mdi-docs* "
                       + std::to_string(idx) + ") \"" + lisp_escape(answer) + "\")";
    eval_str(form.c_str());
}

// KIND is "KEYWORD" or "FILE"; PROMPT the read's prompt text; KWORDS a
// "|"-separated keyword list (for KEYWORD). Driver thread -> posts to Qt thread.
extern "C" cl_object cadgui_request_dialog(cl_object idx_obj, cl_object kind_obj,
                                           cl_object prompt_obj, cl_object kw_obj) {
    int idx = (int)ecl_to_fixnum(idx_obj);
    if (idx < 0 || idx >= 16) return ECL_NIL;
    g_dialogRequests++;
    std::string kind   = lisp_string(kind_obj);
    std::string prompt = lisp_string(prompt_obj);
    std::string kwcsv  = lisp_string(kw_obj);
    // Headless: never open a real modal (it would hang offscreen). The self-tests
    // drive their answers through cadgui-doc-feed directly, so just leave the read
    // parked -- do not post, do not clear the gate here.
    if (g_mdiHeadless.load()) return ECL_NIL;
    // The driver re-polls every step while the read stays parked; post the modal
    // only on the nil->set transition. The Qt handler clears the gate once it has
    // fed the answer, so the next parked read posts its own dialog.
    if (g_docDialogPending[idx].exchange(true)) return ECL_NIL;
    QMetaObject::invokeMethod(qApp, [idx, kind, prompt, kwcsv] {
        std::string answer;
        if (kind == "FILE") {
            QString caption = prompt.empty() ? QStringLiteral("Save drawing as")
                                             : QString::fromUtf8(prompt.c_str());
            // cadgui writes DXF (this build has no LibreDWG codec), so DXF is the
            // default format and the default name carries .dxf -- a .dwg save would
            // error in the engine. The user can still pick .dwg; QUIT then reports
            // the save failure instead of looping (quit-save-reprompt).
            QString chosen = QFileDialog::getSaveFileName(
                nullptr, caption, QStringLiteral("drawing.dxf"),
                QStringLiteral("AutoCAD DXF (*.dxf);;AutoCAD Drawing (*.dwg);;All files (*)"));
            answer = chosen.toUtf8().constData();       // "" when cancelled
        } else { // KEYWORD
            QMessageBox box;
            box.setWindowTitle(QStringLiteral("cadgui"));
            box.setText(prompt.empty() ? QStringLiteral("Choose:")
                                       : QString::fromUtf8(prompt.c_str()));
            // One button per keyword, in order; remember which keyword each is.
            std::vector<QPushButton *> buttons;
            std::vector<std::string>   keys;
            QString csv = QString::fromUtf8(kwcsv.c_str());
            const QStringList parts = csv.split('|', Qt::SkipEmptyParts);
            for (const QString &kw : parts) {
                buttons.push_back(box.addButton(kw, QMessageBox::ActionRole));
                keys.push_back(kw.toUtf8().constData());
            }
            if (buttons.empty())
                box.addButton(QMessageBox::Ok);
            box.exec();
            QAbstractButton *clicked = box.clickedButton();
            for (size_t i = 0; i < buttons.size(); i++)
                if (buttons[i] == clicked) { answer = keys[i]; break; }
            // A closed box with no match feeds "" (treated as no answer / discard).
        }
        cadgui_feed_line(idx, answer);
        if (idx >= 0 && idx < 16) g_docDialogPending[idx].store(false);
    }, Qt::QueuedConnection);
    return ECL_NIL;
}

class MdiCanvas : public QWidget {
public:
    int idx = 0;
    View view;
    bool haveFit = false;
    bool viewReady = false;
    QPointF cursorDev;
    // The command line to route typing to (see Canvas::commandEdit); set by the
    // document window after it builds its edit.
    QLineEdit *commandEdit = nullptr;
    // ClickFocus so a pick click gives the canvas keyboard focus and a following
    // Enter/Escape reaches keyPressEvent to end a variable-point pick (the chain).
    MdiCanvas() { setMinimumSize(360, 300); setMouseTracking(true); setFocusPolicy(Qt::ClickFocus); }
    // Give the view a sane default BEFORE any geometry exists, so the first
    // getpoint clicks map to reasonable world coordinates. Without this the
    // default view (scale 1, origin at the top-left corner) turned a click into
    // world (devX, -devY) -- hundreds of units away -- so the first LINE landed
    // far off and looked like nothing was drawn. A later fit-to-first-geometry
    // (haveFit) still recentres once a line appears.
    void ensureViewInit() {
        if (!viewReady && width() > 0 && height() > 0) {
            view.fit(-10, -10, 10, 10, width(), height(), 28);
            viewReady = true;
        }
    }
    void feedPoint(double wx, double wy) {
        char form[220];
        std::snprintf(form, sizeof form,
            "(clautolisp.cadgui:cadgui-doc-feed-point *mdi-ws* (aref *mdi-docs* %d) %.10g %.10g)",
            idx, wx, wy);
        eval_str(form);
    }
    // Refresh dimInferActive from the engine: the general DIM command publishes
    // *CADGUI-HOVER-INFER* in the document's namespace while it is picking its object.
    // Cheap, and called only while an object selection is open (feat-cadgui-interactive-
    // dim-command slice 5).
    void refreshDimInfer() {
        char form[128];
        std::snprintf(form, sizeof form,
            "(clautolisp.cadgui:cadgui-doc-hover-infer (aref *mdi-docs* %d))", idx);
        dimInferActive = (eval_str(form) != ECL_NIL);
    }
    // Refresh dimHintLabel: the dimension type the general DIM command would infer for
    // the hover-highlighted object, from cadgui-doc-infer-dim-type (slice 5). Called when
    // the DIM hover-handle changes; clears the hint when no DIM object is under the cursor.
    void refreshDimHint() {
        if (dimInferActive && !hoverHandle.empty()) {
            std::string q = "(clautolisp.cadgui:cadgui-doc-infer-dim-type (aref *mdi-docs* "
                + std::to_string(idx) + ") " + lisp_string_literal(hoverHandle) + ")";
            dimHintLabel = lisp_string(eval_str(q.c_str()));
        } else {
            dimHintLabel.clear();
        }
    }
    // Headless hover driver (slice 5): move the cursor to world (WX,WY) and, if the
    // general DIM command is picking its object, run the same hover hit-test
    // mouseMoveEvent does during the pick -- so the offscreen self-test can assert the
    // live hover-highlight (and the inferred-type hint) appear on the entity under the
    // cursor during a DIM pick.
    void feedHover(double wx, double wy) {
        cursorDev = view.toDev(wx, wy);
        if (!gripDragging && !selPressed && !panning &&
            doc_wants_point(idx) && !doc_wants_select(idx)) {
            refreshDimInfer();
            hoverHandle = dimInferActive ? primAtDev(docPrims(), cursorDev) : std::string();
            refreshDimHint();
        }
        update();
    }
    // Test accessors (slice 5): dimHoverHit is true when a DIM object pick is active AND
    // an entity is hover-highlighted under the cursor; dimHint is the inferred-type label.
    bool dimHoverHit() const { return dimInferActive && !hoverHandle.empty(); }
    std::string dimHint() const { return dimHintLabel; }
    // Publish this document's pick tolerance (drawing units) from the CURRENT
    // view scale, so a human click within PICKBOX device pixels of an object's
    // outline selects it (cadgui-entsel-pickbox-and-selection-polish). Called at
    // the top of every left-click: the scale is read here on the Qt thread and
    // the value is set keyed by document, so the pick -- which runs later on the
    // document's own context thread -- uses the right view's tolerance. Without
    // it the engine's exact 1e-3-unit headless tolerance makes a human click
    // (always a few hundredths of a unit off) miss.
    void syncPickTolerance() {
        const double pickboxDevicePixels = 10.0;   // half-box, cf. the osnap APERTURE
        double tol = pickboxDevicePixels / (view.scale > 1e-9 ? view.scale : 1.0);
        char form[200];
        std::snprintf(form, sizeof form,
            "(clautolisp.cadgui:cadgui-doc-set-pick-tolerance *mdi-ws* (aref *mdi-docs* %d) %.10g)",
            idx, tol);
        eval_str(form);
    }
    // Enter/Escape: feed an EMPTY line to this document, ending the current getpoint
    // (getpoint nil) so a variable-point command (the LINE chain) terminates. Unlike
    // :eof this does NOT end the document's command loop.
    void feedCancel() {
        char form[160];
        std::snprintf(form, sizeof form,
            "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* (aref *mdi-docs* %d) \"\")", idx);
        eval_str(form);
    }
    // Feed a verbatim selection token ("."/"W"/"C") to this document. Safe to call
    // in sequence with feedPoint: the driver mailbox queues the lines, so a
    // multi-line gesture (mode + two corners) is delivered in order to the loop's
    // getstring + getpoint reads.
    void feedLine(const char *s) {
        char form[200];
        std::snprintf(form, sizeof form,
            "(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* (aref *mdi-docs* %d) \"%s\")", idx, s);
        eval_str(form);
    }
    // Feed the finished selection gesture (see +cadgui-select-body+): a plain click
    // picks the one entity under it ("." + point); a drag-box window/crossing-selects
    // (left->right = window "W", right->left = crossing "C") feeding mode + 2 corners.
    // The single-pick token is "." (NOT "P", which is the typed Previous keyword).
    void feedSelectGesture() {
        QPointF a = view.toWorld(selPressDev.x(), selPressDev.y());
        if (selDragging) {
            QPointF b = view.toWorld(selCurDev.x(), selCurDev.y());
            const char *mode = (selCurDev.x() >= selPressDev.x()) ? "W" : "C";
            gui_log(std::string("doc ") + std::to_string(idx) + " gesture box " + mode
                    + " (" + std::to_string(a.x()) + "," + std::to_string(a.y()) + ")-("
                    + std::to_string(b.x()) + "," + std::to_string(b.y()) + ")");
            feedLine(mode);
            feedPoint(a.x(), a.y());
            feedPoint(b.x(), b.y());
        } else {
            gui_log(std::string("doc ") + std::to_string(idx) + " gesture pick ("
                    + std::to_string(a.x()) + "," + std::to_string(a.y()) + ")");
            feedLine(".");
            feedPoint(a.x(), a.y());
        }
    }
    // Feed the finished fence/polygon LASSO: the mode token, each world vertex,
    // then an empty line ending the vertex getpoint loop. Shift builds a polygon
    // (WP/CP by direction), Ctrl a fence (F).
    void feedLasso() {
        const char *mode = lasso_mode(selPolyWorld, lassoFence);
        gui_log(std::string("doc ") + std::to_string(idx) + " gesture lasso " + mode
                + " (" + std::to_string(selPolyWorld.size()) + " vertices)");
        feedLine(mode);
        for (const QPointF &v : selPolyWorld) feedPoint(v.x(), v.y());
        feedLine("");                            // end the vertex loop (getpoint -> nil)
    }
    // Fit the view to this document's geometry (View menu). Computes the bounding
    // box from the prims the canvas already holds (read under the lock, same as
    // paintEvent) -- no Lisp call, so it is safe on the Qt thread. Keeps the
    // current view when the document is empty.
    void zoomExtents() {
        std::vector<Prim> prims;
        if (idx >= 0 && idx < (int)g_mdidocs.size() && g_mdidocs[idx]) {
            std::lock_guard<std::mutex> g(g_mdidocs[idx]->mutex); prims = g_mdidocs[idx]->prims;
        }
        bool any = false; double x0=0, y0=0, x1=0, y1=0;
        for (const Prim &pr : prims)
            for (size_t i = 0; i + 1 < pr.pts.size(); i += 2) {
                double x = pr.pts[i], y = pr.pts[i+1];
                if (!any) { x0 = x1 = x; y0 = y1 = y; any = true; }
                else { x0 = std::min(x0,x); y0 = std::min(y0,y); x1 = std::max(x1,x); y1 = std::max(y1,y); }
            }
        if (any && width() > 0 && height() > 0) {
            view.fit(x0, y0, x1, y1, width(), height(), 28);
            viewReady = true;
            update();
        }
    }
    // --- interactive grips (cadgui-3 slice 3c) -------------------------------
    // This document's current grips (the pick's handles), read under the lock --
    // the same list paintEvent draws.
    std::vector<Grip> docGrips() const {
        std::vector<Grip> g;
        if (idx >= 0 && idx < (int)g_mdidocs.size() && g_mdidocs[idx]) {
            std::lock_guard<std::mutex> lk(g_mdidocs[idx]->mutex);
            g = g_mdidocs[idx]->grips;
        }
        return g;
    }
    // Index of the grip within the pick aperture of device point D, or -1.
    int gripAtDev(const std::vector<Grip> &grips, QPointF d) const {
        const double r = 6.0;                        // aperture, device px
        for (int i = 0; i < (int)grips.size(); ++i) {
            QPointF gd = view.toDev(grips[i].x, grips[i].y);
            if (std::hypot(gd.x() - d.x(), gd.y() - d.y()) <= r) return i;
        }
        return -1;
    }
    // The document's display primitives (world coords), for idle hover hit-testing.
    std::vector<Prim> docPrims() const {
        std::vector<Prim> p;
        if (idx >= 0 && idx < (int)g_mdidocs.size() && g_mdidocs[idx]) {
            std::lock_guard<std::mutex> lk(g_mdidocs[idx]->mutex);
            p = g_mdidocs[idx]->prims;
        }
        return p;
    }
    // Distance from device point P to segment A-B (device px).
    static double segDistDev(QPointF p, QPointF a, QPointF b) {
        double vx = b.x()-a.x(), vy = b.y()-a.y();
        double wx = p.x()-a.x(), wy = p.y()-a.y();
        double L2 = vx*vx + vy*vy;
        double t = (L2 > 0) ? (wx*vx + wy*vy)/L2 : 0.0;
        t = t < 0 ? 0 : (t > 1 ? 1 : t);
        double cx = a.x() + t*vx, cy = a.y() + t*vy;
        return std::hypot(p.x()-cx, p.y()-cy);
    }
    // Handle of the display primitive nearest device point D within the pick
    // aperture (point-to-segment distance over the prim's segment chain), or "".
    // This is the HOVER hit-test (visual only): it names what an idle click would
    // pick-first, without touching the engine's selection (cadgui-interactive-ux-pass1 B3c).
    std::string primAtDev(const std::vector<Prim> &prims, QPointF d) const {
        const double r = 6.0;                        // aperture, device px (as grips)
        double best = r; std::string hit;
        for (const Prim &pr : prims) {
            QVector<QPointF> poly;
            for (size_t i=0;i+1<pr.pts.size();i+=2) poly.push_back(view.toDev(pr.pts[i],pr.pts[i+1]));
            if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
            for (int i=0;i+1<poly.size();++i) {
                double dd = segDistDev(d, poly[i], poly[i+1]);
                if (dd < best) { best = dd; hit = pr.handle; }
            }
            if (poly.size()==1) {                    // a point entity
                double dd = std::hypot(poly[0].x()-d.x(), poly[0].y()-d.y());
                if (dd < best) { best = dd; hit = pr.handle; }
            }
        }
        return hit;
    }
    // Submit a command line to THIS document -- the same path as typing it and
    // pressing Enter (DocWindow's returnPressed -> postDocEvalCommand), so it runs
    // on the document thread and the after-command publish refreshes the view.
    void feedCommandLine(const char *form) {
        if (!commandEdit) return;
        commandEdit->setText(QString::fromUtf8(form));
        emit commandEdit->returnPressed();
    }
    // Noun-first selection: pick the entity at (WX,WY) so its grips show (or clear
    // the pick when the click hits nothing). CLAL-PICK runs on the document thread.
    void pickFirstAt(double wx, double wy) {
        char form[160];
        std::snprintf(form, sizeof form,
                      "(command \"CLAL-PICK\" \"%.10g,%.10g\")", wx, wy);
        feedCommandLine(form);
    }
    // Apply the grabbed grip (its world position GX,GY) to destination DX,DY.
    // CLAL-GRIPEDIT finds the grip nearest GX,GY on the current pick and stretches
    // it (the last-pick fallback makes a centre MOVE grip work too).
    void applyGripEdit(double gx, double gy, double dx, double dy) {
        char form[256];
        std::snprintf(form, sizeof form,
                      "(command \"CLAL-GRIPEDIT\" \"%.10g,%.10g\" \"%.10g,%.10g\")",
                      gx, gy, dx, dy);
        feedCommandLine(form);
    }
    // --- object snaps (slice 3d) ---------------------------------------------
    // If a published snap candidate lies within the aperture of world point W,
    // set OUT / TYPE to the nearest one and return true. The aperture is 10
    // device px (AutoCAD's APERTURE default) converted to world via the scale.
    bool snapWorld(QPointF w, QPointF &out, std::string &type) const {
        std::vector<Grip> snaps;
        if (idx >= 0 && idx < (int)g_mdidocs.size() && g_mdidocs[idx]) {
            std::lock_guard<std::mutex> lk(g_mdidocs[idx]->mutex);
            snaps = g_mdidocs[idx]->snaps;
        }
        if (snaps.empty()) return false;
        double apWorld = 10.0 / (view.scale > 1e-9 ? view.scale : 1.0);
        double best = apWorld; bool found = false;
        for (const Grip &s : snaps) {
            double d = std::hypot(s.x - w.x(), s.y - w.y());
            if (d <= best) { best = d; out = QPointF(s.x, s.y); type = s.role; found = true; }
        }
        return found;
    }
protected:
    void mousePressEvent(QMouseEvent *e) override {
        if (e->button() == Qt::LeftButton) {
            ensureViewInit();
            syncPickTolerance();                 // pickbox-sized tolerance for this view scale
            double dx = e->position().x(), dy = e->position().y();
            QPointF w = view.toWorld(dx, dy);
            char buf[160];
            std::snprintf(buf, sizeof buf,
                "doc %d click: dev=(%.1f,%.1f) world=(%.4g,%.4g) viewReady=%d haveFit=%d",
                idx, dx, dy, w.x(), w.y(), (int)viewReady, (int)haveFit);
            // A click answers a point request only.  At the idle command
            // prompt the document parks on the same channel, so an
            // unconditional feed would be read as a command line (the
            // printed coordinates ran as a form).  Ignore it there.
            if (!doc_wants_point(idx)) {
                // Idle (no command running): hot-grip grab, else noun-first pick.
                std::vector<Grip> grips = docGrips();
                int hit = gripAtDev(grips, e->position());
                if (hit >= 0) {                  // grab the grip under the cursor
                    gripDragging = true; hotGrip = hit;
                    grabGx = grips[hit].x; grabGy = grips[hit].y;
                    gui_log(std::string(buf) + " -- grip grab");
                    update();
                    return;
                }
                gui_log(std::string(buf) + " -- pick-first select");
                pickFirstAt(w.x(), w.y());       // select the entity here (or clear)
                return;
            }
            if (doc_wants_select(idx)) {         // object-selection: begin a gesture
                bool mod = (e->modifiers() & (Qt::ShiftModifier | Qt::ControlModifier));
                if (lassoActive || mod) {        // polygon/fence lasso: add a vertex
                    if (!lassoActive) { lassoActive = true;
                                        lassoFence = (e->modifiers() & Qt::ControlModifier); }
                    selPolyWorld.push_back(w);
                    gui_log(std::string(buf) + " -- lasso vertex");
                    update();
                    return;
                }
                selPressed = true; selDragging = false;
                selPressDev = selCurDev = e->position();
                gui_log(std::string(buf) + " -- selection gesture begin");
                return;
            }
            // A click answers a getpoint -- snapped to a nearby object-snap
            // candidate when one is within the aperture (slice 3d).
            { QPointF sp; std::string st;
              if (snapWorld(w, sp, st)) {
                  gui_log(std::string(buf) + " -- osnap " + st);
                  feedPoint(sp.x(), sp.y());
              } else { gui_log(buf); feedPoint(w.x(), w.y()); } }
        } else if (e->button() == Qt::MiddleButton) { panning = true; panFrom = e->position(); }
    }
    void mouseMoveEvent(QMouseEvent *e) override {
        cursorDev = e->position();
        // Idle hover: highlight the grip under the cursor, else the ENTITY under it,
        // so the user sees what a modeless click would grab / pick-first (nothing
        // else active). While grabbing, cursorDev alone drives the rubber-band.
        if (!gripDragging && !selPressed && !panning && !doc_wants_point(idx)) {
            hotGrip = gripAtDev(docGrips(), cursorDev);
            std::string h = (hotGrip < 0) ? primAtDev(docPrims(), cursorDev) : std::string();
            if (h != hoverHandle) {
                hoverHandle = h;
                if (!h.empty())
                    gui_log("[cadgui] doc " + std::to_string(idx) + " hover: entity " + h);
            }
            dimHintLabel.clear();            // idle hover is not a DIM inference
        } else if (!gripDragging && !selPressed && !panning &&
                   doc_wants_point(idx) && !doc_wants_select(idx)) {
            // An entity/point read is open (entsel is a :entity read -- doc_wants_point
            // yet NOT the :string object-selection, so doc_wants_select is false). The
            // general DIM command wants the live hover-highlight shown DURING its object
            // pick so the user sees which object DIM will dimension before clicking
            // (feat-cadgui-interactive-dim-command slice 5). *CADGUI-HOVER-INFER* is set
            // ONLY around DIM's entsel (not its placement getpoint), so refreshDimInfer
            // lights the hover up for exactly that phase and nothing else.
            refreshDimInfer();
            std::string h = dimInferActive ? primAtDev(docPrims(), cursorDev) : std::string();
            if (h != hoverHandle) { hoverHandle = h; refreshDimHint(); }
        } else if (!hoverHandle.empty() || !dimHintLabel.empty()) {
            hoverHandle.clear();
            dimHintLabel.clear();
        }
        // Object-snap preview while picking a point (slice 3d): mark the nearest
        // snap candidate under the cursor.
        hasSnap = false;
        if (doc_wants_point(idx) && !doc_wants_select(idx) && !gripDragging) {
            QPointF sp; std::string st;
            if (snapWorld(view.toWorld(cursorDev.x(), cursorDev.y()), sp, st)) {
                hasSnap = true; snapX = sp.x(); snapY = sp.y(); snapType = st;
            }
        }
        if (selPressed) {                        // track the rubber-band box
            selCurDev = e->position();
            if ((selCurDev - selPressDev).manhattanLength() > 3) selDragging = true;
        }
        if (panning) { QPointF d = e->position() - panFrom; view.ox += d.x(); view.oy += d.y();
                       panFrom = e->position(); }
        update();
    }
    void mouseReleaseEvent(QMouseEvent *e) override {
        if (e->button() == Qt::MiddleButton) panning = false;
        else if (e->button() == Qt::LeftButton && gripDragging) {
            // Drop the grabbed grip at the release point -> stretch it there.
            gripDragging = false;
            QPointF d = view.toWorld(e->position().x(), e->position().y());
            applyGripEdit(grabGx, grabGy, d.x(), d.y());
            hotGrip = -1; update();
        }
        else if (e->button() == Qt::LeftButton && selPressed) {
            selPressed = false;
            selCurDev = e->position();            // the release point is the box's final corner
            if ((selCurDev - selPressDev).manhattanLength() > 3) selDragging = true;
            feedSelectGesture();
            selDragging = false; update();
        }
    }
    void leaveEvent(QEvent *) override {         // drop the hover highlight off-canvas
        if (!hoverHandle.empty() || !dimHintLabel.empty()) {
            hoverHandle.clear(); dimHintLabel.clear(); update();
        }
    }
    void wheelEvent(QWheelEvent *e) override {
        view.zoomAt(e->position(), (e->angleDelta().y() > 0) ? 1.15 : 1.0/1.15); update();
    }
    void keyPressEvent(QKeyEvent *e) override {
        // Escape abandons an in-progress grip drag (the grip snaps back), with no
        // command running to cancel -- handled before the awaiting-read path.
        if (e->key() == Qt::Key_Escape && gripDragging) {
            gripDragging = false; hotGrip = -1; update();
            return;
        }
        // Enter/Escape while this document is awaiting input ends the current read
        // with an empty line: the variable-point LINE chain terminates, and the
        // object-selection loop (:string) closes its selection.
        if ((e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter ||
             e->key() == Qt::Key_Escape) && doc_wants_point(idx)) {
            if (lassoActive) {                         // commit (or drop) the lasso
                if ((int)selPolyWorld.size() >= (lassoFence ? 2 : 3)) feedLasso();
                lassoActive = false; lassoFence = false; selPolyWorld.clear(); update();
            } else if (doc_wants_select(idx)) feedLine("");   // end the object selection
            else                       feedCancel();
            return;
        }
        // Everything else is keyboard input for the command line: forward it there
        // and move the keyboard focus with it. Zoom Extents is a toolbar/menu action,
        // not a bare-letter canvas key.
        if (commandEdit) {
            commandEdit->setFocus(Qt::OtherFocusReason);
            QApplication::sendEvent(commandEdit, e);
            return;
        }
        QWidget::keyPressEvent(e);
    }
    void paintEvent(QPaintEvent *) override {
        ensureViewInit();                        // sane default view (world [-10,10])
        // NOTE: deliberately NO auto-fit-to-geometry here. An earlier version
        // refit the view to the first drawn entity's bounding box, which ZOOMED
        // the view the moment the first line appeared -- so the line no longer
        // sat where the user had clicked (it rescaled under them). Interactive
        // drawing must keep the view fixed: a click maps through the current
        // view and the line is drawn at those same world coordinates, unchanged.
        // The user pans (middle-drag) / zooms (wheel) explicitly; geometry drawn
        // outside the default view is reached that way (zoom-extents is a later
        // addition). haveFit stays false (still logged, for click diagnostics).
        std::vector<Prim> prims, selected; std::vector<Grip> grips;
        { std::lock_guard<std::mutex> g(g_mdidocs[idx]->mutex); prims = g_mdidocs[idx]->prims;
          selected = g_mdidocs[idx]->selected; grips = g_mdidocs[idx]->grips; }
        QPainter g(this);
        g.setRenderHint(QPainter::Antialiasing, true);
        g.fillRect(rect(), QColor(18, 22, 30));
        g.setPen(QPen(QColor(55, 64, 78), 1.0));
        g.drawLine(view.toDev(-1e5,0), view.toDev(1e5,0));
        g.drawLine(view.toDev(0,-1e5), view.toDev(0,1e5));
        for (const Prim &pr : prims) {
            if (pr.kind == "TEXT") { draw_text_prim(g, pr, view.toDev(pr.tx, pr.ty), view.scale); continue; }
            if (pr.kind == "MTEXT") { draw_mtext_prim(g, pr, view); continue; }
            if (pr.kind == "FILL") { draw_fill_prim(g, pr, view); continue; }
            g.setPen(pen_for_prim(pr, view.scale));
            QVector<QPointF> poly;
            for (size_t i=0;i+1<pr.pts.size();i+=2) poly.push_back(view.toDev(pr.pts[i],pr.pts[i+1]));
            if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
            if (poly.size()>=2) g.drawPolyline(poly.constData(), poly.size());
            else if (poly.size()==1) g.drawPoint(poly.first());
        }
        // Idle HOVER highlight (B3c): the entity under the cursor, so a modeless
        // click's pick-first target is visible before it is selected. A soft cyan
        // overdraw, skipped when that entity is already the (brighter) entsel
        // selection or a grip drag is in progress.
        if (!hoverHandle.empty() && !gripDragging) {
            bool isSel = false;
            for (const Prim &pr : selected) if (pr.handle == hoverHandle) { isSel = true; break; }
            if (!isSel) {
                QPen hv(QColor(120, 220, 255)); hv.setWidthF(2.0);
                g.setPen(hv);
                for (const Prim &pr : prims) if (pr.handle == hoverHandle) {
                    QVector<QPointF> poly;
                    for (size_t i=0;i+1<pr.pts.size();i+=2) poly.push_back(view.toDev(pr.pts[i],pr.pts[i+1]));
                    if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
                    if (poly.size()>=2) g.drawPolyline(poly.constData(), poly.size());
                    else if (poly.size()==1) g.drawPoint(poly.first());
                }
            }
        }
        // The general DIM inferred-type hint (slice 5): a short label beside the cursor
        // naming the dimension DIM would create for the hover-highlighted object
        // ("LINEAR"/"DIAMETER"/"RADIUS"), so the user knows what clicking will make.
        if (!dimHintLabel.empty()) {
            QString lab = QString::fromUtf8(dimHintLabel.c_str());
            QFont f = g.font(); f.setPointSizeF(9.0); g.setFont(f);
            QFontMetricsF fm(f);
            QPointF at = cursorDev + QPointF(14, -10);
            QRectF box(at.x(), at.y() - fm.ascent(),
                       fm.horizontalAdvance(lab) + 8, fm.height() + 2);
            g.setPen(Qt::NoPen);
            g.setBrush(QColor(20, 40, 55, 210));
            g.drawRoundedRect(box, 3, 3);
            g.setBrush(Qt::NoBrush);
            g.setPen(QColor(150, 230, 255));
            g.drawText(QPointF(box.x() + 4, at.y() + fm.descent() - 1), lab);
        }
        // The entsel selection, overdrawn highlighted (thick dashed white), as the
        // single-document canvas does -- the MDI had no highlight before (B3).
        if (!selected.empty()) {
            QPen hp(QColor(255, 255, 255)); hp.setWidthF(3.0); hp.setStyle(Qt::DashLine);
            g.setPen(hp);
            for (const Prim &pr : selected) {
                QVector<QPointF> poly;
                for (size_t i=0;i+1<pr.pts.size();i+=2) poly.push_back(view.toDev(pr.pts[i],pr.pts[i+1]));
                if (pr.closed && !poly.isEmpty()) poly.push_back(poly.first());
                if (poly.size()>=2) g.drawPolyline(poly.constData(), poly.size());
                else if (poly.size()==1) g.drawPoint(poly.first());
            }
        }
        // The selection's grips (B3), with the hovered/grabbed one hot (slice 3c).
        paintGrips(g, view, grips, (hotGrip < (int)grips.size()) ? hotGrip : -1);
        if (gripDragging) {                          // live grip-drag rubber-band
            g.setPen(QPen(QColor(255, 210, 90), 1.0, Qt::DashLine));
            g.drawLine(view.toDev(grabGx, grabGy), cursorDev);
            g.setPen(QColor(255, 210, 90));
            g.drawEllipse(cursorDev, 3.0, 3.0);
        }
        if (idx >= 0 && idx < 16 && g_docAwait[idx].load() && g_docInCommand[idx].load()) {
            // Crosshair ONLY while a command is mid-run and awaiting input (a
            // getpoint), NOT at the top-level command prompt -- both park on the
            // document's input channel and so both show as "awaiting input" in
            // pending-requests, which made "specify point:" stick forever after a
            // command finished. g_docInCommand (set when a command is submitted,
            // cleared by the after-command publish) distinguishes the two.
            g.setPen(QPen(QColor(255, 210, 90), 1.0, Qt::DashLine));
            g.drawLine(QPointF(0, cursorDev.y()), QPointF(width(), cursorDev.y()));
            g.drawLine(QPointF(cursorDev.x(), 0), QPointF(cursorDev.x(), height()));
            // The prompt: dynamic input (slice 3e) draws it with the text being
            // typed in a box floating at the cursor when DYNMODE's pointer-input
            // bit is on (the default); DYNMODE 0 falls back to the top-left prompt.
            std::string promptText;
            { std::lock_guard<std::mutex> lk(g_docPromptMutex); promptText = g_docPrompt[idx]; }
            if (promptText.empty())
                promptText = doc_wants_select(idx) ? "select objects:" : "specify point:";
            QString prompt = QString::fromUtf8(promptText.c_str());
            QString typed = commandEdit ? commandEdit->text() : QString();
            if (g_docDynmode[idx].load() & 1) {
                paintDynInput(g, cursorDev, prompt, typed);
            } else {
                g.setPen(QColor(255, 210, 90));
                g.drawText(8, 18, typed.isEmpty() ? prompt : prompt + "  " + typed);
            }
            // the pending-element ghost, following the cursor (B1)
            paintPreview(g, view, loadDocPreview(idx),
                         view.toWorld(cursorDev.x(), cursorDev.y()));
            // the object-snap marker at the snapped point (slice 3d)
            if (hasSnap) paintSnapMarker(g, view.toDev(snapX, snapY), snapType);
        }
        // The rubber-band selection box (same convention as the single-document
        // canvas): solid green = window (L->R), dashed blue = crossing (R->L).
        if (selPressed && selDragging) {
            bool window = (selCurDev.x() >= selPressDev.x());
            QColor edge = window ? QColor(120, 220, 160) : QColor(120, 180, 230);
            QPen pen(edge); pen.setWidthF(1.2);
            pen.setStyle(window ? Qt::SolidLine : Qt::DashLine);
            g.setPen(pen);
            QRectF box = QRectF(selPressDev, selCurDev).normalized();
            g.fillRect(box, QColor(edge.red(), edge.green(), edge.blue(), 40));
            g.drawRect(box);
        }
        // The lasso in progress: polygon (dashed, closed) or fence (solid, open).
        if (lassoActive && !selPolyWorld.isEmpty()) {
            QColor edge = lassoFence ? QColor(230, 180, 120) : QColor(160, 210, 120);
            QPen pen(edge); pen.setWidthF(1.2);
            pen.setStyle(lassoFence ? Qt::SolidLine : Qt::DashLine);
            g.setPen(pen);
            QVector<QPointF> dev;
            for (const QPointF &v : selPolyWorld) dev.push_back(view.toDev(v.x(), v.y()));
            if (!lassoFence && dev.size() >= 2) dev.push_back(dev.first());
            if (dev.size() >= 2) g.drawPolyline(dev.constData(), dev.size());
            for (const QPointF &d : dev) g.drawEllipse(d, 2.5, 2.5);
        }
    }
private:
    bool panning = false; QPointF panFrom;
    // Rubber-band selection gesture state (only while doc_wants_select).
    bool selPressed = false, selDragging = false;
    QPointF selPressDev, selCurDev;
    // Polygon/fence lasso state: vertices accumulated (world), fence vs polygon.
    bool lassoActive = false, lassoFence = false;
    QVector<QPointF> selPolyWorld;
    // Interactive-grip state (slice 3c): HOTGRIP is the grip under the cursor in
    // idle (hover highlight), -1 for none; GRIPDRAGGING is true while a grabbed
    // grip is being dragged; GRABG{X,Y} is that grip's world position (the pick
    // CLAL-GRIPEDIT is fed on release).
    int hotGrip = -1;
    bool gripDragging = false;
    // Display-list handle under the idle cursor -> a soft hover highlight (B3c),
    // so a modeless click's pick-first target is visible before it is selected.
    std::string hoverHandle;
    // feat-cadgui-interactive-dim-command slice 5: true while the general DIM command is
    // picking its object (its *CADGUI-HOVER-INFER* is set), so the entity under the cursor
    // is hover-highlighted DURING the object pick -- the idle hover-highlight is otherwise
    // suppressed while a command reads input. Refreshed from cadgui-doc-hover-infer.
    bool dimInferActive = false;
    // The dimension type the general DIM command would infer for the hover-highlighted
    // object ("LINEAR"/"DIAMETER"/"RADIUS"/""), shown as a short hint beside the cursor
    // during the DIM object pick (feat-cadgui-interactive-dim-command slice 5).
    std::string dimHintLabel;
    double grabGx = 0.0, grabGy = 0.0;
    // Object-snap state (slice 3d): HASSNAP is true when the cursor is within the
    // aperture of a snap candidate while a point is being picked; SNAPX/SNAPY is
    // that candidate's world position and SNAPTYPE its snap type (the marker glyph).
    bool hasSnap = false;
    double snapX = 0.0, snapY = 0.0;
    std::string snapType;
};

// Installed on a command-line QLineEdit so the application's Undo / Redo
// accelerators reach the DRAWING even while the line has the keyboard. A focused
// QLineEdit claims Cmd/Ctrl+Z (and Redo) by accepting their ShortcutOverride event
// for its own text undo, which suppresses the Edit -> Undo menu accelerator. This
// filter consumes the ShortcutOverride for EXACTLY Undo/Redo before the line edit
// can claim it, so the event stays un-accepted and the QAction fires. Everything
// else (Cut/Copy/Paste and all text editing) is left untouched.
class UndoRedoShortcutReleaser : public QObject {
public:
    using QObject::QObject;
protected:
    bool eventFilter(QObject *obj, QEvent *ev) override {
        if (ev->type() == QEvent::ShortcutOverride) {
            auto *ke = static_cast<QKeyEvent *>(ev);
            if (ke->matches(QKeySequence::Undo) || ke->matches(QKeySequence::Redo))
                return true;          // line edit never claims it -> the accelerator fires
        }
        return QObject::eventFilter(obj, ev);
    }
};

class DocWindow : public QWidget {
public:
    MdiCanvas *canvas; QLineEdit *cmd; QLabel *promptLine; int idx;
    DocWindow(int i) : idx(i) {
        auto *lay = new QVBoxLayout(this); lay->setContentsMargins(0,0,0,0); lay->setSpacing(0);
        // The per-window menu bar: like the single-document shell, every
        // MODEL-MUTATING item dispatches a registered action -- but through the
        // WORKSPACE route (cadgui-workspace-invoke-action), which feeds the
        // command text to THIS window's document so it runs on that document's
        // scheduler context. The Lisp bindings for these signals ("mdi-menu/...",
        // "mdi-command-line-submit") are declared in
        // cadgui-register-builtin-driveability; the guard enforces each names a
        // registered action. Document lifecycle (New/Close document) and view-only
        // items (Zoom Extents) / Quit do not mutate a document model, so they act
        // on the workspace / widgets directly and are not bound.
        // Create the canvas before the menu bar so the Edit menu can scope its
        // clipboard/erase keyboard accelerators to it (canvas->addAction with
        // Qt::WidgetWithChildrenShortcut). It is still added to the layout below, after
        // the menu bar and ribbon, so the on-screen order is unchanged.
        canvas = new MdiCanvas; canvas->idx = i;
        buildMenuBar(lay);
        buildRibbon(lay);                        // toolbar: same actions, workspace-routed
        // This document's own command-prompt line: shows ITS current prompt
        // (populated by doc_set_prompt_line from cadgui_gui_await) just above the
        // command input, so prompts read at the document, per-document.
        promptLine = new QLabel; promptLine->setText(QString());
        promptLine->setStyleSheet("QLabel { color:#8fd0ff; padding:1px 6px; }");
        cmd = new QLineEdit; cmd->setPlaceholderText("command, e.g. (command \"LINE\" (getpoint) (getpoint))");
        // Let the Edit>Undo / Redo accelerators (Cmd/Ctrl+Z, Cmd+Shift+Z / Ctrl+Y) reach
        // the DRAWING even while the command line holds the keyboard (its default). A
        // focused QLineEdit otherwise claims those keys by accepting their ShortcutOverride
        // event for its own text undo, which suppresses the menu accelerator -- so Cmd-Z
        // looked dead. The filter consumes the ShortcutOverride for EXACTLY Undo/Redo, so
        // the line edit never claims them and the QAction fires; Cut/Copy/Paste and all
        // other text editing are untouched, so pasting a (command ...) still works.
        cmd->installEventFilter(new UndoRedoShortcutReleaser(cmd));
        lay->addWidget(canvas, 1); lay->addWidget(promptLine, 0); lay->addWidget(cmd, 0);
        QObject::connect(cmd, &QLineEdit::returnPressed, this, [this] {
            std::string s = cmd->text().toStdString(); cmd->clear();
            if (s.empty()) return;
            gui_log("doc " + std::to_string(idx) + " command: " + s);
            // "mdi-command-line-submit" -> :eval-command, carrying the typed text.
            postDocEvalCommand(s);
        });
        canvas->commandEdit = cmd;                   // route canvas typing to the command line
        // Keep the in-canvas dynamic-input box (slice 3e) in step with what is
        // typed: a repaint on every command-line edit so the floating prompt
        // echoes keystrokes at the cursor as they land.
        MdiCanvas *cv = canvas;
        QObject::connect(cmd, &QLineEdit::textChanged, canvas, [cv] { cv->update(); });
        cmd->setFocus();                             // the command line holds the keyboard by default
        // Cmd/Ctrl+N: open a new document window; Cmd/Ctrl+W: close this one.
        // QKeySequence::New/Close are the standard sequences (Cmd+N / Cmd+W on
        // macOS, Ctrl+N / Ctrl+W elsewhere). WindowShortcut (the default) so each
        // window owns its own copy -- the FOCUSED window handles it, with no
        // "ambiguous shortcut" clash between the N document windows.
        auto *newSc = new QShortcut(QKeySequence::New, this);
        QObject::connect(newSc, &QShortcut::activated, this, [] { cadgui_mdi_new_document(); });
        auto *closeSc = new QShortcut(QKeySequence::Close, this);
        QObject::connect(closeSc, &QShortcut::activated, this, [this] { cadgui_mdi_close_document(idx); });
    }
private:
    // Dispatch a no-argument document-feedable action against THIS window's
    // document through the workspace action layer. A command is about to run, so
    // mark the document in-command (lets the canvas show the picking crosshair).
    void postDocAction(const char *keyword) {
        if (idx >= 0 && idx < 16) g_docInCommand[idx].store(true);
        std::string form = "(clautolisp.cadgui:cadgui-workspace-invoke-action *mdi-ws* (aref *mdi-docs* "
                           + std::to_string(idx) + ") " + keyword + ")";
        eval_str(form.c_str());
    }
    // The command line: :eval-command carrying the typed AutoLISP (escaped as a
    // Lisp string literal), dispatched against THIS window's document.
    void postDocEvalCommand(const std::string &s) {
        if (idx >= 0 && idx < 16) g_docInCommand[idx].store(true);
        std::string esc; for (char c : s) { if (c=='"'||c=='\\') esc.push_back('\\'); esc.push_back(c); }
        std::string form = "(clautolisp.cadgui:cadgui-workspace-invoke-action *mdi-ws* (aref *mdi-docs* "
                           + std::to_string(idx) + ") :eval-command \"" + esc + "\")";
        eval_str(form.c_str());
    }
    void buildMenuBar(QVBoxLayout *lay) {
        auto *mb = new QMenuBar(this);
        QMenu *file = mb->addMenu("&File");
        QAction *aNew = file->addAction("&New Document");       // lifecycle: not bound
        aNew->setShortcut(QKeySequence::New);
        QObject::connect(aNew, &QAction::triggered, this, [] { cadgui_mdi_new_document(); });
        QAction *aClose = file->addAction("&Close Document");   // lifecycle: not bound
        aClose->setShortcut(QKeySequence::Close);
        QObject::connect(aClose, &QAction::triggered, this, [this] { cadgui_mdi_close_document(idx); });
        file->addSeparator();
        // Save / Save As run the real commands through the document (QSAVE writes
        // the drawing, prompting "Save drawing as:" for an untitled one; SAVEAS
        // always prompts) -- the same path as typing them, so the shell's file
        // dialog appears under FILEDIA.
        QAction *aSave = file->addAction("&Save");
        aSave->setShortcut(QKeySequence::Save);                  // Ctrl/Cmd+S
        QObject::connect(aSave, &QAction::triggered, this,
                         [this] { postDocEvalCommand("(command \"QSAVE\")"); });
        QAction *aSaveAs = file->addAction("Save &As...");
        aSaveAs->setShortcut(QKeySequence::SaveAs);              // Ctrl/Cmd+Shift+S
        QObject::connect(aSaveAs, &QAction::triggered, this,
                         [this] { postDocEvalCommand("(command \"SAVEAS\")"); });
        file->addSeparator();
        QAction *aQuit = file->addAction("&Quit");
        aQuit->setShortcut(QKeySequence::Quit);
        // Route Quit / the Quit shortcut through the QUIT command (the same path as
        // typing it), so a modified drawing gets the "Save changes? [Yes/No/Cancel]"
        // prompt and Cancel aborts -- rather than QApplication::quit() ending the
        // program unconditionally and losing unsaved changes. QUIT resolves the save
        // decisions, then its CADOR-EXIT-HOOK (cadgui-request-exit) posts
        // QApplication::quit() on the Qt main thread.
        QObject::connect(aQuit, &QAction::triggered, this,
                         [this] { postDocEvalCommand("(command \"QUIT\")"); });
        // Edit menu: each item runs the matching command through the document (the
        // same path as typing it). Undo / Redo get GLOBAL accelerators (Cmd/Ctrl+Z,
        // Cmd+Shift+Z / Ctrl+Y): the command line's UndoRedoShortcutReleaser event
        // filter (installed below) stops a focused QLineEdit from swallowing Cmd-Z via
        // ShortcutOverride for its own text undo, so these fire wherever the keyboard
        // is and Cmd-Z undoes the DRAWING -- which is why Cmd-Z looked dead before.
        // Cut / Copy / Paste / Erase get accelerators SCOPED to
        // the canvas (WidgetWithChildrenShortcut): they act on the drawing only when
        // the canvas has focus, leaving Cmd/Ctrl+X/C/V and Delete to edit command-line
        // text (so pasting a (command ...) still works) when it holds the keyboard.
        // Cut / Copy / Erase act on a pick-first selection, else they prompt
        // "Select objects"; Paste prompts for the insertion point.
        QMenu *edit = mb->addMenu("&Edit");
        auto addEditItem = [&](const char *label, const char *command,
                               const QKeySequence &seq, bool global) {
            QAction *a = edit->addAction(label);
            if (!seq.isEmpty()) {
                a->setShortcut(seq);
                a->setShortcutContext(global ? Qt::WindowShortcut
                                             : Qt::WidgetWithChildrenShortcut);
                if (!global) canvas->addAction(a);   // accelerator live only on the canvas
            }
            std::string cmd = command;
            QObject::connect(a, &QAction::triggered, this,
                             [this, cmd] { postDocEvalCommand("(command \"" + cmd + "\")"); });
            return a;
        };
        addEditItem("&Undo", "_U", QKeySequence::Undo, true);
        addEditItem("&Redo", "REDO", QKeySequence::Redo, true);
        edit->addSeparator();
        addEditItem("Cu&t", "CUTCLIP", QKeySequence::Cut, false);
        addEditItem("&Copy", "COPYCLIP", QKeySequence::Copy, false);
        addEditItem("&Paste", "PASTECLIP", QKeySequence::Paste, false);
        edit->addSeparator();
        addEditItem("&Erase", "ERASE", QKeySequence::Delete, false);
        QMenu *draw = mb->addMenu("&Draw");
        QAction *aLine = draw->addAction("&Line");              // mdi-menu/Draw/Line -> :draw-line
        QObject::connect(aLine, &QAction::triggered, this, [this] { postDocAction(":draw-line"); });
        QAction *aLines = draw->addAction("Line &Chain");       // mdi-menu/Draw/Lines -> :draw-lines
        QObject::connect(aLines, &QAction::triggered, this, [this] { postDocAction(":draw-lines"); });
        QAction *aCircle = draw->addAction("&Circle");          // mdi-menu/Draw/Circle -> :draw-circle
        QObject::connect(aCircle, &QAction::triggered, this, [this] { postDocAction(":draw-circle"); });
        QAction *aArc = draw->addAction("&Arc");                // mdi-menu/Draw/Arc -> :draw-arc
        QObject::connect(aArc, &QAction::triggered, this, [this] { postDocAction(":draw-arc"); });
        QAction *aRect = draw->addAction("&Rectangle");         // mdi-menu/Draw/Rectangle -> :draw-rectangle
        QObject::connect(aRect, &QAction::triggered, this, [this] { postDocAction(":draw-rectangle"); });
        QAction *aPoly = draw->addAction("&Polygon");           // mdi-menu/Draw/Polygon -> :draw-polygon
        QObject::connect(aPoly, &QAction::triggered, this, [this] { postDocAction(":draw-polygon"); });
        QAction *aEllipse = draw->addAction("&Ellipse");        // mdi-menu/Draw/Ellipse -> :draw-ellipse
        QObject::connect(aEllipse, &QAction::triggered, this, [this] { postDocAction(":draw-ellipse"); });
        QAction *aPoint = draw->addAction("Poin&t");            // mdi-menu/Draw/Point -> :draw-point
        QObject::connect(aPoint, &QAction::triggered, this, [this] { postDocAction(":draw-point"); });
        QAction *aSpline = draw->addAction("&Spline");          // mdi-menu/Draw/Spline -> :draw-spline
        QObject::connect(aSpline, &QAction::triggered, this, [this] { postDocAction(":draw-spline"); });
        QAction *aDonut = draw->addAction("&Donut");            // mdi-menu/Draw/Donut -> :draw-donut
        QObject::connect(aDonut, &QAction::triggered, this, [this] { postDocAction(":draw-donut"); });
        QAction *aPolyline = draw->addAction("Pol&yline");      // mdi-menu/Draw/Polyline -> :draw-polyline
        QObject::connect(aPolyline, &QAction::triggered, this, [this] { postDocAction(":draw-polyline"); });
        QAction *aSolid = draw->addAction("S&olid");            // mdi-menu/Draw/Solid -> :draw-solid
        QObject::connect(aSolid, &QAction::triggered, this, [this] { postDocAction(":draw-solid"); });
        QAction *aMline = draw->addAction("&Multiline");        // mdi-menu/Draw/Multiline -> :draw-mline
        QObject::connect(aMline, &QAction::triggered, this, [this] { postDocAction(":draw-mline"); });
        QAction *aHatch = draw->addAction("&Hatch");            // mdi-menu/Draw/Hatch -> :hatch
        QObject::connect(aHatch, &QAction::triggered, this, [this] { postDocAction(":hatch"); });
        QAction *aBoundary = draw->addAction("&Boundary");      // mdi-menu/Draw/Boundary -> :boundary
        QObject::connect(aBoundary, &QAction::triggered, this, [this] { postDocAction(":boundary"); });
        QAction *aHatchEdit = draw->addAction("Hatch &Edit");   // mdi-menu/Draw/HatchEdit -> :hatchedit
        QObject::connect(aHatchEdit, &QAction::triggered, this, [this] { postDocAction(":hatchedit"); });
        QAction *aCircleDlg = draw->addAction("Circle by &Parameters...");  // mdi-dialog/add-circle
        QObject::connect(aCircleDlg, &QAction::triggered, this, [this] { openAddCircleDialog(); });
        QMenu *modify = mb->addMenu("&Modify");
        QAction *aGrip = modify->addAction("Grip &Stretch");    // mdi-menu/Modify/Grip Stretch -> :grip-stretch
        QObject::connect(aGrip, &QAction::triggered, this, [this] { postDocAction(":grip-stretch"); });
        QAction *aMove = modify->addAction("&Move");            // mdi-menu/Modify/Move -> :move
        QObject::connect(aMove, &QAction::triggered, this, [this] { postDocAction(":move"); });
        QAction *aErase = modify->addAction("&Erase");          // mdi-menu/Modify/Erase -> :erase
        QObject::connect(aErase, &QAction::triggered, this, [this] { postDocAction(":erase"); });
        QAction *aCopy = modify->addAction("&Copy");            // mdi-menu/Modify/Copy -> :copy
        QObject::connect(aCopy, &QAction::triggered, this, [this] { postDocAction(":copy"); });
        QAction *aRotate = modify->addAction("&Rotate");        // mdi-menu/Modify/Rotate -> :rotate
        QObject::connect(aRotate, &QAction::triggered, this, [this] { postDocAction(":rotate"); });
        QAction *aScale = modify->addAction("&Scale");          // mdi-menu/Modify/Scale -> :scale
        QObject::connect(aScale, &QAction::triggered, this, [this] { postDocAction(":scale"); });
        QAction *aMirror = modify->addAction("Mirro&r");        // mdi-menu/Modify/Mirror -> :mirror
        QObject::connect(aMirror, &QAction::triggered, this, [this] { postDocAction(":mirror"); });
        QAction *aOffset = modify->addAction("&Offset");        // mdi-menu/Modify/Offset -> :offset
        QObject::connect(aOffset, &QAction::triggered, this, [this] { postDocAction(":offset"); });
        QAction *aExplode = modify->addAction("E&xplode");      // mdi-menu/Modify/Explode -> :explode
        QObject::connect(aExplode, &QAction::triggered, this, [this] { postDocAction(":explode"); });
        QAction *aBreak = modify->addAction("&Break");          // mdi-menu/Modify/Break -> :break
        QObject::connect(aBreak, &QAction::triggered, this, [this] { postDocAction(":break"); });
        QAction *aFillet = modify->addAction("&Fillet");        // mdi-menu/Modify/Fillet -> :fillet
        QObject::connect(aFillet, &QAction::triggered, this, [this] { postDocAction(":fillet"); });
        QAction *aChamfer = modify->addAction("C&hamfer");      // mdi-menu/Modify/Chamfer -> :chamfer
        QObject::connect(aChamfer, &QAction::triggered, this, [this] { postDocAction(":chamfer"); });
        QAction *aStretch = modify->addAction("&Stretch");      // mdi-menu/Modify/Stretch -> :stretch
        QObject::connect(aStretch, &QAction::triggered, this, [this] { postDocAction(":stretch"); });
        QAction *aLengthen = modify->addAction("&Lengthen");    // mdi-menu/Modify/Lengthen -> :lengthen
        QObject::connect(aLengthen, &QAction::triggered, this, [this] { postDocAction(":lengthen"); });
        QAction *aMatch = modify->addAction("Match &Properties");// mdi-menu/Modify/MatchProp -> :matchprop
        QObject::connect(aMatch, &QAction::triggered, this, [this] { postDocAction(":matchprop"); });
        QAction *aTrim = modify->addAction("&Trim");            // mdi-menu/Modify/Trim -> :trim
        QObject::connect(aTrim, &QAction::triggered, this, [this] { postDocAction(":trim"); });
        QAction *aExtend = modify->addAction("E&xtend");        // mdi-menu/Modify/Extend -> :extend
        QObject::connect(aExtend, &QAction::triggered, this, [this] { postDocAction(":extend"); });
        QAction *aArrayR = modify->addAction("Rectangular &Array");// mdi-menu/Modify/ArrayRect -> :array-rect
        QObject::connect(aArrayR, &QAction::triggered, this, [this] { postDocAction(":array-rect"); });
        QAction *aArrayP = modify->addAction("&Polar Array");   // mdi-menu/Modify/ArrayPolar -> :array-polar
        QObject::connect(aArrayP, &QAction::triggered, this, [this] { postDocAction(":array-polar"); });
        QAction *aArray3 = modify->addAction("&3D Array");      // mdi-menu/Modify/Array3D -> :array-3d
        QObject::connect(aArray3, &QAction::triggered, this, [this] { postDocAction(":array-3d"); });
        QAction *aAlign = modify->addAction("Ali&gn");          // mdi-menu/Modify/Align -> :align
        QObject::connect(aAlign, &QAction::triggered, this, [this] { postDocAction(":align"); });
        QAction *aOverkill = modify->addAction("&Overkill");    // mdi-menu/Modify/Overkill -> :overkill
        QObject::connect(aOverkill, &QAction::triggered, this, [this] { postDocAction(":overkill"); });
        QAction *aXplode = modify->addAction("&Xplode");        // mdi-menu/Modify/Xplode -> :xplode
        QObject::connect(aXplode, &QAction::triggered, this, [this] { postDocAction(":xplode"); });
        QAction *aRotate3d = modify->addAction("3D &Rotate");   // mdi-menu/Modify/Rotate3D -> :rotate3d
        QObject::connect(aRotate3d, &QAction::triggered, this, [this] { postDocAction(":rotate3d"); });
        QAction *aChProp = modify->addAction("Change &Properties");// mdi-menu/Modify/ChProp -> :chprop
        QObject::connect(aChProp, &QAction::triggered, this, [this] { postDocAction(":chprop"); });
        QAction *aChange = modify->addAction("C&hange Point");  // mdi-menu/Modify/Change -> :change
        QObject::connect(aChange, &QAction::triggered, this, [this] { postDocAction(":change"); });
        QAction *aFlatten = modify->addAction("F&latten");      // mdi-menu/Modify/Flatten -> :flatten
        QObject::connect(aFlatten, &QAction::triggered, this, [this] { postDocAction(":flatten"); });
        QAction *aArrayPath = modify->addAction("Path &Array"); // mdi-menu/Modify/ArrayPath -> :array-path
        QObject::connect(aArrayPath, &QAction::triggered, this, [this] { postDocAction(":array-path"); });
        QAction *aJoin = modify->addAction("&Join");            // mdi-menu/Modify/Join -> :join
        QObject::connect(aJoin, &QAction::triggered, this, [this] { postDocAction(":join"); });
        QAction *aDivide = modify->addAction("Di&vide");        // mdi-menu/Modify/Divide -> :divide
        QObject::connect(aDivide, &QAction::triggered, this, [this] { postDocAction(":divide"); });
        QAction *aMeasure = modify->addAction("&Measure");      // mdi-menu/Modify/Measure -> :measure
        QObject::connect(aMeasure, &QAction::triggered, this, [this] { postDocAction(":measure"); });
        QAction *aSetbl = modify->addAction("Set By La&yer");   // mdi-menu/Modify/SetByLayer -> :setbylayer
        QObject::connect(aSetbl, &QAction::triggered, this, [this] { postDocAction(":setbylayer"); });
        QAction *aAddSel = modify->addAction("Add Se&lected");  // mdi-menu/Modify/AddSelected -> :add-selected
        QObject::connect(aAddSel, &QAction::triggered, this, [this] { postDocAction(":add-selected"); });
        QAction *aPEdit = modify->addAction("Edit Pol&yline");  // mdi-menu/Modify/PEdit -> :pedit
        QObject::connect(aPEdit, &QAction::triggered, this, [this] { postDocAction(":pedit"); });
        QAction *aCvt = modify->addAction("&Convert Polyline"); // mdi-menu/Modify/ConvertPoly -> :convertpoly
        QObject::connect(aCvt, &QAction::triggered, this, [this] { postDocAction(":convertpoly"); });
        QMenu *annotate = mb->addMenu("&Annotate");
        QAction *aText = annotate->addAction("&Text");          // mdi-menu/Annotate/Text -> :draw-text
        QObject::connect(aText, &QAction::triggered, this, [this] { postDocAction(":draw-text"); });
        QAction *aMText = annotate->addAction("&MText");        // mdi-menu/Annotate/MText -> :draw-mtext
        QObject::connect(aMText, &QAction::triggered, this, [this] { postDocAction(":draw-mtext"); });
        QAction *aDimLinear = annotate->addAction("&Linear");       // mdi-menu/Annotate/Linear -> :dim-linear
        QObject::connect(aDimLinear, &QAction::triggered, this, [this] { postDocAction(":dim-linear"); });
        QAction *aDimAligned = annotate->addAction("&Aligned");     // mdi-menu/Annotate/Aligned -> :dim-aligned
        QObject::connect(aDimAligned, &QAction::triggered, this, [this] { postDocAction(":dim-aligned"); });
        QAction *aDimAngular = annotate->addAction("A&ngular");     // mdi-menu/Annotate/Angular -> :dim-angular
        QObject::connect(aDimAngular, &QAction::triggered, this, [this] { postDocAction(":dim-angular"); });
        QAction *aDimRadius = annotate->addAction("&Radius");       // mdi-menu/Annotate/Radius -> :dim-radius
        QObject::connect(aDimRadius, &QAction::triggered, this, [this] { postDocAction(":dim-radius"); });
        QAction *aDimDiameter = annotate->addAction("&Diameter");   // mdi-menu/Annotate/Diameter -> :dim-diameter
        QObject::connect(aDimDiameter, &QAction::triggered, this, [this] { postDocAction(":dim-diameter"); });
        QAction *aDimOrdinate = annotate->addAction("&Ordinate");   // mdi-menu/Annotate/Ordinate -> :dim-ordinate
        QObject::connect(aDimOrdinate, &QAction::triggered, this, [this] { postDocAction(":dim-ordinate"); });
        QAction *aDimCenter = annotate->addAction("&Center Mark");  // mdi-menu/Annotate/Center -> :dim-center
        QObject::connect(aDimCenter, &QAction::triggered, this, [this] { postDocAction(":dim-center"); });
        QAction *aLeader = annotate->addAction("Lea&der");          // mdi-menu/Annotate/Leader -> :leader
        QObject::connect(aLeader, &QAction::triggered, this, [this] { postDocAction(":leader"); });
        QAction *aQLeader = annotate->addAction("&Quick Leader");   // mdi-menu/Annotate/QLeader -> :qleader
        QObject::connect(aQLeader, &QAction::triggered, this, [this] { postDocAction(":qleader"); });
        QAction *aMLeader = annotate->addAction("&Multileader");    // mdi-menu/Annotate/MLeader -> :mleader
        QObject::connect(aMLeader, &QAction::triggered, this, [this] { postDocAction(":mleader"); });
        QMenu *view = mb->addMenu("&View");
        QAction *aZoom = view->addAction("Zoom &Extents");      // view only: not bound
        QObject::connect(aZoom, &QAction::triggered, this, [this] { if (canvas) canvas->zoomExtents(); });
        QMenu *settings = mb->addMenu("&Settings");
        QAction *aSysvar = settings->addAction("Set &Sysvar...");  // mdi-dialog/set-sysvar -> :set-sysvar
        QObject::connect(aSysvar, &QAction::triggered, this, [this] { openSetSysvarDialog(); });
        lay->setMenuBar(mb);
    }
    // The MDI ribbon: a toolbar of the same actions as the menu, routed through
    // the workspace dispatch against THIS window's document (post*). A second GUI
    // surface over the one action layer, with its own guard-checked "mdi-ribbon/..."
    // bindings; Zoom Extents is view-only.
    void buildRibbon(QVBoxLayout *lay) {
        auto *tb = new QToolBar("Ribbon", this);
        QAction *rNew = tb->addAction("New Doc");       // lifecycle: not bound
        QObject::connect(rNew, &QAction::triggered, this, [] { cadgui_mdi_new_document(); });
        tb->addSeparator();
        QAction *rLine = tb->addAction("Line");         // mdi-ribbon/Draw/Line -> :draw-line
        QObject::connect(rLine, &QAction::triggered, this, [this] { postDocAction(":draw-line"); });
        QAction *rLines = tb->addAction("Lines");       // mdi-ribbon/Draw/Lines -> :draw-lines
        QObject::connect(rLines, &QAction::triggered, this, [this] { postDocAction(":draw-lines"); });
        QAction *rCircle = tb->addAction("Circle");     // mdi-ribbon/Draw/Circle -> :draw-circle
        QObject::connect(rCircle, &QAction::triggered, this, [this] { postDocAction(":draw-circle"); });
        QAction *rArc = tb->addAction("Arc");           // mdi-ribbon/Draw/Arc -> :draw-arc
        QObject::connect(rArc, &QAction::triggered, this, [this] { postDocAction(":draw-arc"); });
        QAction *rRect = tb->addAction("Rect");         // mdi-ribbon/Draw/Rectangle -> :draw-rectangle
        QObject::connect(rRect, &QAction::triggered, this, [this] { postDocAction(":draw-rectangle"); });
        QAction *rPoly = tb->addAction("Polygon");      // mdi-ribbon/Draw/Polygon -> :draw-polygon
        QObject::connect(rPoly, &QAction::triggered, this, [this] { postDocAction(":draw-polygon"); });
        QAction *rEllipse = tb->addAction("Ellipse");   // mdi-ribbon/Draw/Ellipse -> :draw-ellipse
        QObject::connect(rEllipse, &QAction::triggered, this, [this] { postDocAction(":draw-ellipse"); });
        QAction *rPoint = tb->addAction("Point");       // mdi-ribbon/Draw/Point -> :draw-point
        QObject::connect(rPoint, &QAction::triggered, this, [this] { postDocAction(":draw-point"); });
        QAction *rSpline = tb->addAction("Spline");     // mdi-ribbon/Draw/Spline -> :draw-spline
        QObject::connect(rSpline, &QAction::triggered, this, [this] { postDocAction(":draw-spline"); });
        QAction *rDonut = tb->addAction("Donut");       // mdi-ribbon/Draw/Donut -> :draw-donut
        QObject::connect(rDonut, &QAction::triggered, this, [this] { postDocAction(":draw-donut"); });
        QAction *rPolyline = tb->addAction("Polyline"); // mdi-ribbon/Draw/Polyline -> :draw-polyline
        QObject::connect(rPolyline, &QAction::triggered, this, [this] { postDocAction(":draw-polyline"); });
        QAction *rSolid = tb->addAction("Solid");       // mdi-ribbon/Draw/Solid -> :draw-solid
        QObject::connect(rSolid, &QAction::triggered, this, [this] { postDocAction(":draw-solid"); });
        QAction *rMline = tb->addAction("Multiline");   // mdi-ribbon/Draw/Multiline -> :draw-mline
        QObject::connect(rMline, &QAction::triggered, this, [this] { postDocAction(":draw-mline"); });
        QAction *rHatch = tb->addAction("Hatch");       // mdi-ribbon/Draw/Hatch -> :hatch
        QObject::connect(rHatch, &QAction::triggered, this, [this] { postDocAction(":hatch"); });
        QAction *rBoundary = tb->addAction("Boundary"); // mdi-ribbon/Draw/Boundary -> :boundary
        QObject::connect(rBoundary, &QAction::triggered, this, [this] { postDocAction(":boundary"); });
        QAction *rHatchEdit = tb->addAction("Hatch Edit"); // mdi-ribbon/Draw/HatchEdit -> :hatchedit
        QObject::connect(rHatchEdit, &QAction::triggered, this, [this] { postDocAction(":hatchedit"); });
        QAction *rCircleDlg = tb->addAction("Circle..."); // mdi-dialog/add-circle
        QObject::connect(rCircleDlg, &QAction::triggered, this, [this] { openAddCircleDialog(); });
        tb->addSeparator();
        QAction *rGrip = tb->addAction("Grip Stretch"); // mdi-ribbon/Modify/Grip Stretch -> :grip-stretch
        QObject::connect(rGrip, &QAction::triggered, this, [this] { postDocAction(":grip-stretch"); });
        QAction *rMove = tb->addAction("Move");         // mdi-ribbon/Modify/Move -> :move
        QObject::connect(rMove, &QAction::triggered, this, [this] { postDocAction(":move"); });
        QAction *rErase = tb->addAction("Erase");       // mdi-ribbon/Modify/Erase -> :erase
        QObject::connect(rErase, &QAction::triggered, this, [this] { postDocAction(":erase"); });
        QAction *rCopy = tb->addAction("Copy");         // mdi-ribbon/Modify/Copy -> :copy
        QObject::connect(rCopy, &QAction::triggered, this, [this] { postDocAction(":copy"); });
        QAction *rRotate = tb->addAction("Rotate");     // mdi-ribbon/Modify/Rotate -> :rotate
        QObject::connect(rRotate, &QAction::triggered, this, [this] { postDocAction(":rotate"); });
        QAction *rScale = tb->addAction("Scale");       // mdi-ribbon/Modify/Scale -> :scale
        QObject::connect(rScale, &QAction::triggered, this, [this] { postDocAction(":scale"); });
        QAction *rMirror = tb->addAction("Mirror");     // mdi-ribbon/Modify/Mirror -> :mirror
        QObject::connect(rMirror, &QAction::triggered, this, [this] { postDocAction(":mirror"); });
        QAction *rOffset = tb->addAction("Offset");     // mdi-ribbon/Modify/Offset -> :offset
        QObject::connect(rOffset, &QAction::triggered, this, [this] { postDocAction(":offset"); });
        QAction *rExplode = tb->addAction("Explode");   // mdi-ribbon/Modify/Explode -> :explode
        QObject::connect(rExplode, &QAction::triggered, this, [this] { postDocAction(":explode"); });
        QAction *rBreak = tb->addAction("Break");       // mdi-ribbon/Modify/Break -> :break
        QObject::connect(rBreak, &QAction::triggered, this, [this] { postDocAction(":break"); });
        QAction *rFillet = tb->addAction("Fillet");     // mdi-ribbon/Modify/Fillet -> :fillet
        QObject::connect(rFillet, &QAction::triggered, this, [this] { postDocAction(":fillet"); });
        QAction *rChamfer = tb->addAction("Chamfer");   // mdi-ribbon/Modify/Chamfer -> :chamfer
        QObject::connect(rChamfer, &QAction::triggered, this, [this] { postDocAction(":chamfer"); });
        QAction *rStretch = tb->addAction("Stretch");   // mdi-ribbon/Modify/Stretch -> :stretch
        QObject::connect(rStretch, &QAction::triggered, this, [this] { postDocAction(":stretch"); });
        QAction *rLengthen = tb->addAction("Lengthen"); // mdi-ribbon/Modify/Lengthen -> :lengthen
        QObject::connect(rLengthen, &QAction::triggered, this, [this] { postDocAction(":lengthen"); });
        QAction *rMatch = tb->addAction("Match");       // mdi-ribbon/Modify/MatchProp -> :matchprop
        QObject::connect(rMatch, &QAction::triggered, this, [this] { postDocAction(":matchprop"); });
        QAction *rTrim = tb->addAction("Trim");         // mdi-ribbon/Modify/Trim -> :trim
        QObject::connect(rTrim, &QAction::triggered, this, [this] { postDocAction(":trim"); });
        QAction *rExtend = tb->addAction("Extend");     // mdi-ribbon/Modify/Extend -> :extend
        QObject::connect(rExtend, &QAction::triggered, this, [this] { postDocAction(":extend"); });
        QAction *rArrayR = tb->addAction("Array");      // mdi-ribbon/Modify/ArrayRect -> :array-rect
        QObject::connect(rArrayR, &QAction::triggered, this, [this] { postDocAction(":array-rect"); });
        QAction *rArrayP = tb->addAction("Polar");      // mdi-ribbon/Modify/ArrayPolar -> :array-polar
        QObject::connect(rArrayP, &QAction::triggered, this, [this] { postDocAction(":array-polar"); });
        QAction *rArray3 = tb->addAction("3D Array");   // mdi-ribbon/Modify/Array3D -> :array-3d
        QObject::connect(rArray3, &QAction::triggered, this, [this] { postDocAction(":array-3d"); });
        QAction *rAlign = tb->addAction("Align");       // mdi-ribbon/Modify/Align -> :align
        QObject::connect(rAlign, &QAction::triggered, this, [this] { postDocAction(":align"); });
        QAction *rOverkill = tb->addAction("Overkill"); // mdi-ribbon/Modify/Overkill -> :overkill
        QObject::connect(rOverkill, &QAction::triggered, this, [this] { postDocAction(":overkill"); });
        QAction *rXplode = tb->addAction("Xplode");     // mdi-ribbon/Modify/Xplode -> :xplode
        QObject::connect(rXplode, &QAction::triggered, this, [this] { postDocAction(":xplode"); });
        QAction *rRotate3d = tb->addAction("3D Rotate");// mdi-ribbon/Modify/Rotate3D -> :rotate3d
        QObject::connect(rRotate3d, &QAction::triggered, this, [this] { postDocAction(":rotate3d"); });
        QAction *rChProp = tb->addAction("Props");      // mdi-ribbon/Modify/ChProp -> :chprop
        QObject::connect(rChProp, &QAction::triggered, this, [this] { postDocAction(":chprop"); });
        QAction *rChange = tb->addAction("Change");     // mdi-ribbon/Modify/Change -> :change
        QObject::connect(rChange, &QAction::triggered, this, [this] { postDocAction(":change"); });
        QAction *rFlatten = tb->addAction("Flatten");   // mdi-ribbon/Modify/Flatten -> :flatten
        QObject::connect(rFlatten, &QAction::triggered, this, [this] { postDocAction(":flatten"); });
        QAction *rArrayPath = tb->addAction("Path Array");// mdi-ribbon/Modify/ArrayPath -> :array-path
        QObject::connect(rArrayPath, &QAction::triggered, this, [this] { postDocAction(":array-path"); });
        QAction *rJoin = tb->addAction("Join");         // mdi-ribbon/Modify/Join -> :join
        QObject::connect(rJoin, &QAction::triggered, this, [this] { postDocAction(":join"); });
        QAction *rDivide = tb->addAction("Divide");     // mdi-ribbon/Modify/Divide -> :divide
        QObject::connect(rDivide, &QAction::triggered, this, [this] { postDocAction(":divide"); });
        QAction *rMeasure = tb->addAction("Measure");   // mdi-ribbon/Modify/Measure -> :measure
        QObject::connect(rMeasure, &QAction::triggered, this, [this] { postDocAction(":measure"); });
        QAction *rSetbl = tb->addAction("ByLayer");     // mdi-ribbon/Modify/SetByLayer -> :setbylayer
        QObject::connect(rSetbl, &QAction::triggered, this, [this] { postDocAction(":setbylayer"); });
        QAction *rAddSel = tb->addAction("AddSel");     // mdi-ribbon/Modify/AddSelected -> :add-selected
        QObject::connect(rAddSel, &QAction::triggered, this, [this] { postDocAction(":add-selected"); });
        QAction *rPEdit = tb->addAction("PEdit");       // mdi-ribbon/Modify/PEdit -> :pedit
        QObject::connect(rPEdit, &QAction::triggered, this, [this] { postDocAction(":pedit"); });
        QAction *rCvt = tb->addAction("Convert");       // mdi-ribbon/Modify/ConvertPoly -> :convertpoly
        QObject::connect(rCvt, &QAction::triggered, this, [this] { postDocAction(":convertpoly"); });
        tb->addSeparator();
        QAction *rText = tb->addAction("Text");         // mdi-ribbon/Annotate/Text -> :draw-text
        QObject::connect(rText, &QAction::triggered, this, [this] { postDocAction(":draw-text"); });
        QAction *rMText = tb->addAction("MText");       // mdi-ribbon/Annotate/MText -> :draw-mtext
        QObject::connect(rMText, &QAction::triggered, this, [this] { postDocAction(":draw-mtext"); });
        QAction *rDimLinear = tb->addAction("Linear");     // mdi-ribbon/Annotate/Linear -> :dim-linear
        QObject::connect(rDimLinear, &QAction::triggered, this, [this] { postDocAction(":dim-linear"); });
        QAction *rDimAligned = tb->addAction("Aligned");   // mdi-ribbon/Annotate/Aligned -> :dim-aligned
        QObject::connect(rDimAligned, &QAction::triggered, this, [this] { postDocAction(":dim-aligned"); });
        QAction *rDimAngular = tb->addAction("Angular");   // mdi-ribbon/Annotate/Angular -> :dim-angular
        QObject::connect(rDimAngular, &QAction::triggered, this, [this] { postDocAction(":dim-angular"); });
        QAction *rDimRadius = tb->addAction("Radius");     // mdi-ribbon/Annotate/Radius -> :dim-radius
        QObject::connect(rDimRadius, &QAction::triggered, this, [this] { postDocAction(":dim-radius"); });
        QAction *rDimDiameter = tb->addAction("Diameter"); // mdi-ribbon/Annotate/Diameter -> :dim-diameter
        QObject::connect(rDimDiameter, &QAction::triggered, this, [this] { postDocAction(":dim-diameter"); });
        QAction *rDimOrdinate = tb->addAction("Ordinate"); // mdi-ribbon/Annotate/Ordinate -> :dim-ordinate
        QObject::connect(rDimOrdinate, &QAction::triggered, this, [this] { postDocAction(":dim-ordinate"); });
        QAction *rDimCenter = tb->addAction("Center Mark");// mdi-ribbon/Annotate/Center -> :dim-center
        QObject::connect(rDimCenter, &QAction::triggered, this, [this] { postDocAction(":dim-center"); });
        QAction *rLeader = tb->addAction("Leader");        // mdi-ribbon/Annotate/Leader -> :leader
        QObject::connect(rLeader, &QAction::triggered, this, [this] { postDocAction(":leader"); });
        QAction *rQLeader = tb->addAction("Quick Leader"); // mdi-ribbon/Annotate/QLeader -> :qleader
        QObject::connect(rQLeader, &QAction::triggered, this, [this] { postDocAction(":qleader"); });
        QAction *rMLeader = tb->addAction("Multileader");  // mdi-ribbon/Annotate/MLeader -> :mleader
        QObject::connect(rMLeader, &QAction::triggered, this, [this] { postDocAction(":mleader"); });
        tb->addSeparator();
        QAction *rSysvar = tb->addAction("Sysvar...");  // mdi-dialog/set-sysvar -> :set-sysvar
        QObject::connect(rSysvar, &QAction::triggered, this, [this] { openSetSysvarDialog(); });
        tb->addSeparator();
        QAction *rZoom = tb->addAction("Zoom Extents"); // view only: not bound
        QObject::connect(rZoom, &QAction::triggered, this, [this] { if (canvas) canvas->zoomExtents(); });
        lay->addWidget(tb, 0);
    }
    // The MDI Add-Circle dialog: a typed form (centre X/Y + radius) submitted
    // against THIS window's document through the WORKSPACE dialog route
    // (cadgui-workspace-submit-dialog), so the circle lands in the document's own
    // model. The OK button mutates no model directly -- it posts the submit form.
    void openAddCircleDialog() {
        QDialog dlg(this);
        dlg.setWindowTitle("Add Circle");
        auto *form = new QFormLayout(&dlg);
        auto *ex = new QLineEdit("0"); auto *ey = new QLineEdit("0"); auto *er = new QLineEdit("5");
        form->addRow("Centre X", ex);
        form->addRow("Centre Y", ey);
        form->addRow("Radius", er);
        auto *bb = new QDialogButtonBox(QDialogButtonBox::Ok | QDialogButtonBox::Cancel, &dlg);
        form->addRow(bb);
        QObject::connect(bb, &QDialogButtonBox::accepted, &dlg, &QDialog::accept);
        QObject::connect(bb, &QDialogButtonBox::rejected, &dlg, &QDialog::reject);
        if (dlg.exec() != QDialog::Accepted) return;
        bool okx = false, oky = false, okr = false;
        double x = ex->text().toDouble(&okx), y = ey->text().toDouble(&oky), r = er->text().toDouble(&okr);
        if (!(okx && oky && okr)) { gui_log("add-circle dialog: non-numeric field ignored"); return; }
        char buf[220];
        std::snprintf(buf, sizeof buf,
            "(clautolisp.cadgui:cadgui-workspace-submit-dialog *mdi-ws* (aref *mdi-docs* %d) "
            ":add-circle-dialog (list %.10g %.10g %.10g))",
            idx, x, y, r);
        eval_str(buf);
    }
    // The MDI Set-Sysvar dialog: a NAME + VALUE form submitted against THIS
    // window's document through the WORKSPACE dialog route
    // (cadgui-workspace-submit-dialog -> :set-sysvar), so the sysvar is set on the
    // document's own host. The OK button mutates no state directly.
    void openSetSysvarDialog() {
        QDialog dlg(this);
        dlg.setWindowTitle("Set Sysvar");
        auto *form = new QFormLayout(&dlg);
        auto *en = new QLineEdit("USERS1"); auto *ev = new QLineEdit("");
        form->addRow("Name", en);
        form->addRow("Value", ev);
        auto *bb = new QDialogButtonBox(QDialogButtonBox::Ok | QDialogButtonBox::Cancel, &dlg);
        form->addRow(bb);
        QObject::connect(bb, &QDialogButtonBox::accepted, &dlg, &QDialog::accept);
        QObject::connect(bb, &QDialogButtonBox::rejected, &dlg, &QDialog::reject);
        if (dlg.exec() != QDialog::Accepted) return;
        std::string name = en->text().toStdString(), value = ev->text().toStdString();
        if (name.empty()) { gui_log("set-sysvar dialog: empty name ignored"); return; }
        std::string f = "(clautolisp.cadgui:cadgui-workspace-submit-dialog *mdi-ws* (aref *mdi-docs* "
                      + std::to_string(idx) + ") :set-sysvar-dialog (list "
                      + lisp_string_literal(name) + " " + lisp_string_literal(value) + "))";
        eval_str(f.c_str());
    }
};

// Set document IDX's own command-prompt line (see the forward declaration). Posts
// a queued set-text to the Qt main thread so it is safe to call from the driver
// thread; captures the text by value and re-checks the window still exists.
static void doc_set_prompt_line(int idx, const QString &text) {
    if (idx < 0 || idx >= (int)g_mdiwins.size()) return;
    DocWindow *w = g_mdiwins[idx];
    if (!w) return;
    QMetaObject::invokeMethod(w, [w, text] { if (w && w->promptLine) w->promptLine->setText(text); },
                              Qt::QueuedConnection);
}

// Create the DocWindow + DocView for slot IDX, register them in the pre-sized
// global slots, and show it. Qt-main-thread only (creates widgets). Does NOT
// touch Lisp -- the caller posts the open request separately.
static DocWindow *make_doc_window(int idx) {
    DocView *dv = new DocView; dv->idx = idx;
    DocWindow *w = new DocWindow(idx);
    dv->canvas = w->canvas;
    g_mdidocs[idx] = dv;
    g_mdiwins[idx] = w;
    w->resize(380, 340);
    w->setWindowTitle(QString("cadgui doc %1").arg(QChar('A' + idx)));
    w->move(40 + (idx % 4) * 300, 60 + (idx / 4) * 360);
    w->show();
    return w;
}

// Open a new document (Qt main thread): claim the next high-water index, build
// its window, then POST the open request so the driver opens the Lisp document
// at its safe point. g_mdi_nwins stays in lock-step with the Lisp *mdi-ndocs*.
static void cadgui_mdi_new_document() {
    int idx = g_mdi_nwins;
    if (idx >= CADGUI_MDI_MAX) { gui_log("open refused: 16-document cap reached"); return; }
    g_mdi_nwins++;
    make_doc_window(idx);
    gui_log("open doc " + std::to_string(idx) + " requested");
    eval_str("(mdi-post-open)");
}

// Close a document (Qt main thread): post the close request (the driver ends the
// Lisp document's thread at its safe point) and hide the window now. The slot is
// retired, not reused.
static void cadgui_mdi_close_document(int idx) {
    if (idx < 0 || idx >= CADGUI_MDI_MAX || !g_mdiwins[idx]) return;
    gui_log("close doc " + std::to_string(idx) + " requested");
    g_docAwait[idx].store(false);
    eval_str(("(mdi-post-close " + std::to_string(idx) + ")").c_str());
    g_mdiwins[idx]->hide();
}

// Set up the workspace + documents and the Lisp driver thread. Documents can be
// opened and closed AT RUNTIME: *mdi-docs* is a fixed 16-slot vector (matching
// the C-side g_mdidocs/g_docAwait cap), *mdi-ndocs* the high-water count, and
// MDI-OPEN-DOC / MDI-CLOSE-DOC do the lifecycle. Because the cooperative
// scheduler's resume is non-blocking (a resumed context runs concurrently with
// the driver), the only safe moment to mutate the context list / spawn or end a
// document thread is when NO context is running (SCHEDULER-CURRENT-CONTEXT nil).
// So open/close are REQUESTS: the Qt thread posts (:open) / (:close idx) to the
// *mdi-reqs* mailbox and wakes the driver (SCHEDULER-NOTIFY-DRIVER); the driver
// drains them in its loop, but only while idle (no runner) -- a context still
// running leaves them queued for the next event, which always follows.
static const char *MDI_LIVE_SETUP =
  "(progn"
  "  (defparameter *mdi-ws* (clautolisp.cadgui:cadgui-make-workspace))"
  "  (defparameter *mdi-sched* (clautolisp.cadgui:cadgui-workspace-scheduler *mdi-ws*))"
  "  (defparameter *mdi-docs* (make-array 16 :initial-element nil))"
  "  (defparameter *mdi-ndocs* 0)"
  "  (defparameter *mdi-reqs* (clautolisp.autolisp-runtime:make-park-mailbox))"
  "  (defun mdi-open-doc ()"                        // open+launch the next document; returns its index
  "    (let* ((idx *mdi-ndocs*)"
  "           (key (intern (string (char \"ABCDEFGHIJKLMNOP\" idx)) :keyword))"
  "           (doc (clautolisp.cadgui:cadgui-open-document *mdi-ws* key"
  "                  (lambda (h) (clautolisp.cadgui:cadgui-document-command-loop h"
  "                    (lambda ()"
  "                      (cadgui-gui-log (format nil \"doc ~a after-command: ~a entities\" idx"
  "                        (length (clautolisp.cadgui:cadgui-doc-display-list (aref *mdi-docs* idx)))))"
  "                      (cadgui-mdi-publish idx)))))))"
  "      (setf (aref *mdi-docs* idx) doc)"
  "      (incf *mdi-ndocs*)"
  "      (clautolisp.cadgui:cadgui-workspace-launch *mdi-ws* doc)"
  "      idx))"
  "  (defun mdi-close-doc (idx)"                    // end a document's thread + drop it; retire the slot
  "    (let ((doc (and (< idx *mdi-ndocs*) (aref *mdi-docs* idx))))"
  "      (when doc"
  "        (clautolisp.cadgui:cadgui-close-document *mdi-ws* doc)"
  "        (setf (aref *mdi-docs* idx) nil)"
  "        (cadgui-gui-log (format nil \"closed doc ~a\" idx)))))"
  "  (defun mdi-handle-req (req)"
  "    (case (first req) (:open (mdi-open-doc)) (:close (mdi-close-doc (second req)))))"
  "  (defun mdi-post-open ()"                       // Qt thread: request a new document
  "    (clautolisp.autolisp-runtime:park-mailbox-push *mdi-reqs* (list :open))"
  "    (clautolisp.autolisp-runtime:scheduler-notify-driver *mdi-sched* (list :mdi-wake)))"  // a LIST: drive-step does (first ev)
  "  (defun mdi-post-close (idx)"                   // Qt thread: request a document close
  "    (clautolisp.autolisp-runtime:park-mailbox-push *mdi-reqs* (list :close idx))"
  "    (clautolisp.autolisp-runtime:scheduler-notify-driver *mdi-sched* (list :mdi-wake)))"
  "  (let ((i (mdi-open-doc)))"                     // initial doc 0: open+launch, then drive its park (one at a time)
  "    (cadgui-gui-log (format nil \"setup: doc ~a step=~a\" i (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws*))))"
  "  (let ((i (mdi-open-doc)))"                     // initial doc 1
  "    (cadgui-gui-log (format nil \"setup: doc ~a step=~a\" i (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws*))))"
  "  (mp:process-run-function \"mdi-driver\""
  "    (lambda () (loop"
  "      (let ((ev (clautolisp.cadgui:cadgui-workspace-drive-step *mdi-ws* nil)))"  // nil => block; the live driver never exits on idle
  "        (loop while (and (clautolisp.cadgui:cadgui-workspace-idle-p *mdi-ws*)"  // drain open/close only at a safe (idle) point
  "                         (let ((req (clautolisp.autolisp-runtime:park-mailbox-pop *mdi-reqs* 0)))"
  "                           (if (eq req :timeout) nil (progn (mdi-handle-req req) t))))"
  "              do (progn))"
  "        (let ((reqs (clautolisp.cadgui:cadgui-workspace-pending-requests *mdi-ws*)))"
  "          (cadgui-gui-log (format nil \"driver: ~a  requests=~a\" ev reqs))"
  "          (dotimes (i *mdi-ndocs*)"
  "            (let ((d (aref *mdi-docs* i)))"
  "              (when d"
  "                (let* ((key (clautolisp.cadgui:cadgui-doc-key d))"
  "                       (req (find key reqs :key (lambda (r) (getf r :document))))"
  "                       (dialog (and req (getf req :dialog))))"
  "                  (cond"
  "                    (dialog"                          // render as a modal dialog (slice 4b)
  "                     (cadgui-gui-await i nil nil \"\")"  // no in-canvas crosshair while the modal is up
  "                     (cadgui-request-dialog i (symbol-name dialog)"
  "                                            (or (getf req :prompt) \"\")"
  "                                            (format nil \"~{~A~^|~}\" (getf req :keywords))))"
  "                    (t"
  "                     (cadgui-gui-await i (if req t nil)"
  "                                       (if (and req (eq (getf req :type) :string)) t nil)"
  "                                       (or (getf req :prompt) \"\"))))))))))))))";

static int run_mdi_live(const std::string &grabPrefix) {
    const bool headless = !grabPrefix.empty();
    g_mdiHeadless.store(headless);
    if (headless) qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("offscreen"));
    ecl_def_c_function(c_string_to_object("CADGUI-MDI-PUBLISH"),
                       (cl_objectfn_fixed)cadgui_mdi_publish, 1);
    ecl_def_c_function(c_string_to_object("CADGUI-GUI-LOG"),
                       (cl_objectfn_fixed)cadgui_gui_log, 1);
    ecl_def_c_function(c_string_to_object("CADGUI-CONSOLE-APPEND"),
                       (cl_objectfn_fixed)cadgui_console_append, 1);
    ecl_def_c_function(c_string_to_object("CADGUI-GUI-AWAIT"),
                       (cl_objectfn_fixed)cadgui_gui_await, 4);
    ecl_def_c_function(c_string_to_object("CADGUI-REQUEST-EXIT"),
                       (cl_objectfn_fixed)cadgui_request_exit, 1);
    ecl_def_c_function(c_string_to_object("CADGUI-REQUEST-DIALOG"),
                       (cl_objectfn_fixed)cadgui_request_dialog, 4);

    int argc0 = 0; QApplication app(argc0, nullptr);
    // Pre-size the slot vectors to the 16-document cap and never resize them, so
    // the driver thread can read a slot while the Qt thread assigns another.
    g_mdidocs.assign(CADGUI_MDI_MAX, nullptr);
    g_mdiwins.assign(CADGUI_MDI_MAX, nullptr);
    const int N = 2;
    for (int i = 0; i < N; i++) make_doc_window(i);
    g_mdi_nwins = N;                             // high-water, in lock-step with *mdi-ndocs*
    if (!headless) {                             // a trace console mirrors every action/command/message
        g_console = new QPlainTextEdit;
        g_console->setReadOnly(true);
        g_console->setWindowTitle("cadgui trace");
        g_console->resize(860, 320);
        g_console->move(40, 440);
        g_console->show();
        auto *consoleNew = new QShortcut(QKeySequence::New, g_console);
        QObject::connect(consoleNew, &QShortcut::activated, g_console, [] { cadgui_mdi_new_document(); });
        // Route the command-line REPL transcript into the console (A3).
        eval_str("(setq clautolisp.cadgui:*cadgui-console-hook* "
                 "(function cl-user::cadgui-console-append))");
    }
    // Run the setup (defines the workspace, launches docs, starts the driver
    // thread) AFTER the windows + console exist, so the driver's logs reach the
    // console and publish has its DocViews.
    eval_str(MDI_LIVE_SETUP);
    // Install the host exit hook on the SHARED cador host (now that MDI_LIVE_SETUP
    // created it): QUIT / EXIT -> host-request-exit -> this hook -> cadgui-request-
    // exit, which posts QApplication::quit() to the Qt main thread. It must be a
    // host-object slot, not a global special -- the document context threads do not
    // see a special's global value, but they do see the shared host's slots.
    // NB cadgui-request-exit is referenced BARE (not cl-user::): the C functions
    // intern into eval_str's post-setup *package*, exactly as MDI_LIVE_SETUP calls
    // (cadgui-mdi-publish ...) bare; a cl-user:: qualifier names a different, unbound
    // symbol and the funcall would be silently swallowed by the command loop.
    eval_str("(setf (clautolisp.cador:cador-exit-hook "
             "(clautolisp.cadgui:cadgui-doc-host (aref *mdi-docs* 0))) "
             "(lambda (h s) (declare (ignore h)) (cadgui-request-exit s)))");
    // Visual demo (CADGUI_MDI_DEMO_QUITDIALOG): live windows on a REAL display,
    // auto-driven so the actual save-on-quit QMessageBox pops (for a screenshot /
    // by-eye check). Draws a line in doc A from typed coords (DBMOD>0), then types
    // a bare QUIT: cador marks the "Save changes?" getkword for a dialog (slice 4b)
    // and the driver posts the real modal, whose box.exec() holds it on screen.
    // Not an assertion path; only meaningful non-headless.
    if (!headless && std::getenv("CADGUI_MDI_DEMO_QUITDIALOG")) {
        static QTimer *dt = new QTimer();
        static int s = 0;
        QObject::connect(dt, &QTimer::timeout, &app, [] {
            auto typ = [](int w, const char *t) {
                g_mdiwins[w]->cmd->setText(t);
                emit g_mdiwins[w]->cmd->returnPressed();
            };
            switch (s++) {
              case 2: typ(0, "(command \"LINE\" \"0,0\" \"6,4\" \"\")"); break;
              case 6: typ(0, "(command \"QUIT\")"); break;   // -> real save-changes modal
              default: break;
            }
        });
        dt->start(200);
    }
    if (!headless) return app.exec();            // live: real windows on a display

    // Headless open/close self-test (CADGUI_MDI_OPENCLOSE): open a THIRD document
    // AT RUNTIME, draw a line in it, then close it -- exercising the exact C+Lisp
    // path the live Ctrl+N / Ctrl+W shortcuts drive (make_doc_window + mdi-post-
    // open/close + the driver-thread drain). Asserts: the runtime-opened doc drew
    // its own line (1 prim); closing it dropped key :C from the workspace and
    // ended its thread (:alive nil).
    if (std::getenv("CADGUI_MDI_OPENCLOSE")) {
        static int s = 0, drewPrims = -1;
        static bool hadKeyC = false, goneKeyC = false, aliveAfter = true;
        QTimer t;
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 2: cadgui_mdi_new_document(); break;         // open doc 2 (window + Lisp doc :C)
              case 6: g_mdiwins[2]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
                      emit g_mdiwins[2]->cmd->returnPressed(); break;
              case 8:  g_mdiwins[2]->canvas->feedPoint(0, 0); break;
              case 10: g_mdiwins[2]->canvas->feedPoint(4, 4); break;
              // (no :eof -- doc 2 stays live/parked at its command prompt; close
              //  it the way Ctrl+W does, which must end the live thread.)
              case 16:
                  eval_str("(defparameter *oc-doc* (aref *mdi-docs* 2))");
                  drewPrims = (int)ecl_to_fixnum(
                      eval_str("(length (clautolisp.cadgui:cadgui-doc-display-list *oc-doc*))"));
                  hadKeyC = eval_str("(if (member :c (clautolisp.cadgui:cadgui-workspace-document-keys *mdi-ws*)) t nil)")
                            != ECL_NIL;
                  cadgui_mdi_close_document(2); break;          // close doc 2
              case 22: {
                  goneKeyC = eval_str("(if (member :c (clautolisp.cadgui:cadgui-workspace-document-keys *mdi-ws*)) t nil)")
                             == ECL_NIL;
                  aliveAfter = eval_str("(if (getf (clautolisp.cadgui:cadgui-document-state *oc-doc*) :alive) t nil)")
                               != ECL_NIL;
                  bool pass = (drewPrims == 1) && hadKeyC && goneKeyC && !aliveAfter;
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi openclose drewPrims=%d hadKeyC=%d goneKeyC=%d aliveAfter=%d => %s\n",
                      drewPrims, (int)hadKeyC, (int)goneKeyC, (int)aliveAfter, pass ? "PASS" : "FAIL");
                  app.exit(pass ? 0 : 1); break;
              }
              default: break;
            }
        });
        t.start(25);
        return app.exec();
    }

    // Headless repeated-command self-test (CADGUI_MDI_REPEAT): the 2.5.16 live
    // crash sequence -- a line in doc A, a line in doc B, then a SECOND line in
    // doc B (and a second in A). The plain headless run below issues only ONE
    // command per document, which never exercised a document's second command.
    // Steps are spaced 100 ms apart so each command parks before its input
    // arrives (no reliance on input queueing).
    //
    // It also sends REAL mouse presses through MdiCanvas::mousePressEvent (not
    // feedPoint): one on doc A while it is idle at its command prompt, and the
    // two points of doc B's second LINE, which must be ACCEPTED as points. The
    // idle click is now a NOUN-FIRST (pick-first) selection (slice 3c): it runs a
    // controlled CLAL-PICK -- NOT the printed coordinates evaluated as a form, the
    // original cadgui-mdi-click-at-prompt-runs-as-command bug. On empty doc A it
    // selects nothing (draws nothing: primsA stays 2) but is itself a command, so
    // it adds exactly ONE publish -> publishesA = 3 (pick + two LINEs), while
    // doc B's in-command clicks add no command -> publishesB = 2.
    if (std::getenv("CADGUI_MDI_REPEAT")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto click = [](int w, double dx, double dy) {   // a real left-click at device (dx,dy)
            QWidget *c = g_mdiwins[w]->canvas;
            QPointF d(dx, dy);
            QMouseEvent press(QEvent::MouseButtonPress, d, c->mapToGlobal(d.toPoint()),
                              Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &press);
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  click(0, 120, 120); break;            // doc A idle at its prompt: ignored
              case 3:  line(0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 7:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;
              case 9:  line(1); break;
              case 11: g_mdiwins[1]->canvas->feedPoint(0, 0); break;
              case 13: g_mdiwins[1]->canvas->feedPoint(9, 9); break;
              case 15: line(1); break;                      // 2nd command in doc B
              case 17: click(1, 100, 100); break;           // getpoint pending: accepted
              case 19: click(1, 200, 150); break;
              case 21: line(0); break;                      // 2nd command in doc A
              case 23: g_mdiwins[0]->canvas->feedPoint(2, 0); break;
              case 25: g_mdiwins[0]->canvas->feedPoint(2, 6); break;
              case 32: {
                  size_t pa, pb;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  { std::lock_guard<std::mutex> g(g_mdidocs[1]->mutex); pb = g_mdidocs[1]->prims.size(); }
                  int na = g_docPublishes[0].load(), nb = g_docPublishes[1].load();
                  bool pass = (pa == 2 && pb == 2 && na == 3 && nb == 2);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi repeat primsA=%zu primsB=%zu publishesA=%d publishesB=%d => %s\n",
                      pa, pb, na, nb, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);                      // skip teardown (threads parked)
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless (quit)-on-a-document self-test (CADGUI_MDI_QUIT): typing (quit) on a
    // document's command line used to abort the whole app -- autolisp-termination
    // is a serious-condition, so it escaped the ignore-errors in
    // cadgui-document-command-loop, reached *debugger-hook*, and (ext:quit) on the
    // document thread faulted the Qt main thread (SIGABRT). Now (quit) aborts the
    // routine to the prompt and the app lives. Draw a line in doc A, type (quit),
    // then draw a SECOND line: the app must still be alive and doc A must take the
    // second command (2 prims). Reaching the check at all proves there was no abort.
    if (std::getenv("CADGUI_MDI_QUIT")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;
              case 7:  typ(0, "(quit)"); break;            // must NOT abort the app
              case 9:  line(0); break;                     // doc A still takes a command
              case 11: g_mdiwins[0]->canvas->feedPoint(2, 0); break;
              case 13: g_mdiwins[0]->canvas->feedPoint(2, 6); break;
              case 20: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 2);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi quit primsA=%zu (want 2, app survived (quit)) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);                     // skip teardown (threads parked)
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless QUIT-command self-test (CADGUI_MDI_QUITCMD): the QUIT / EXIT command,
    // typed on a DOCUMENT's command line, must fire the host-exit REQUEST through the
    // *cador-exit-hook* to cadgui-request-exit (g_exitRequests) WITHOUT exiting the
    // process off the document thread and without aborting the app. g_suppressRealQuit
    // keeps the request from ending the event loop so we can still assert: draw a line
    // in doc A, type (command "_QUIT" "_N"), draw a SECOND line; the app must be alive,
    // doc A must take the second command (2 prims), and the request must have reached C.
    if (std::getenv("CADGUI_MDI_QUITCMD")) {
        g_suppressRealQuit.store(true);
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;
              case 7:  typ(0, "(command \"_QUIT\" \"_N\")"); break;  // request, no abort
              case 9:  line(0); break;                               // doc A still alive
              case 11: g_mdiwins[0]->canvas->feedPoint(2, 0); break;
              case 13: g_mdiwins[0]->canvas->feedPoint(2, 6); break;
              case 20: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  int req = g_exitRequests.load();
                  bool pass = (pa == 2) && (req >= 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi quitcmd primsA=%zu exitRequests=%d "
                      "(want 2 and >=1, app survived QUIT command) => %s\n",
                      pa, req, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless QUIT-dialog self-test (CADGUI_MDI_QUITDIALOG): a BARE QUIT (no
    // pre-supplied disposition) on a document with a modified drawing must prompt
    // "Save changes to NAME? [Yes/No/Cancel]" via host-getkword -- which, with
    // keywords + CMDDIA on (default) and no "-" projection, cador marks for a GUI
    // dialog (slice 4b). We cannot open a real modal offscreen, so the driver
    // loop's dialog branch is counted (g_dialogRequests) and then the answer is
    // fed directly, exactly as the Qt QMessageBox handler would: draw a line in
    // doc A (DBMOD>0), type (command "QUIT"), confirm the driver reached the
    // dialog branch, feed "No" (discard), and confirm the quit then requested exit.
    if (std::getenv("CADGUI_MDI_QUITDIALOG")) {
        g_suppressRealQuit.store(true);
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;
              case 7:  typ(0, "(command \"QUIT\")"); break;        // bare -> prompts
              case 12: {                                           // driver reached the dialog
                  if (g_dialogRequests.load() >= 1)
                      cadgui_feed_line(0, "No");                   // answer as the modal would
                  break;
              }
              case 20: {
                  int dlg = g_dialogRequests.load();
                  int req = g_exitRequests.load();
                  bool pass = (dlg >= 1) && (req >= 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi quitdialog dialogRequests=%d exitRequests=%d "
                      "(want both >=1, bare QUIT prompted then exited) => %s\n",
                      dlg, req, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless dash-projected command self-test (CADGUI_MDI_DASHLINE): typing a
    // bare "-LINE" at a document command line (slice 5 / criterion "-CMD") runs the
    // interactive LINE chain in CONSOLE projection -- it reads its points at the
    // command line and still accepts canvas clicks. Draw a segment via two fed
    // points + Enter, then assert ONE primitive was created and the app survived.
    if (std::getenv("CADGUI_MDI_DASHLINE")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "-LINE"); break;                     // dash-projected bare command
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;  // start (canvas click)
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;  // segment 1
              case 7:  cadgui_feed_line(0, ""); break;             // Enter -> end the chain
              case 20: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dashline primsA=%zu "
                      "(want 1, -LINE drew via command line + canvas clicks) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless QUIT-with-save self-test (CADGUI_MDI_QUITSAVE): (command "_QUIT" "_Y")
    // on a session with a modified UNTITLED drawing SAVES it before exiting -- _Y
    // saves every modified drawing, and an untitled one prompts "Save drawing as:"
    // (a file read; headless feeds the path as the QFileDialog would). Draw a line
    // in doc A (DBMOD>0), type (command "_QUIT" "_Y"), feed a temp .dxf path at the
    // save prompt, then assert the FILE WAS WRITTEN and exit was requested.
    if (std::getenv("CADGUI_MDI_QUITSAVE")) {
        g_suppressRealQuit.store(true);
        static int s = 0;
        static std::string savePath =
            std::string("/tmp/cadgui-quitsave-") + std::to_string(::getpid()) + ".dxf";
        ::unlink(savePath.c_str());
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;
              case 7:  typ(0, "(command \"_QUIT\" \"_Y\")"); break;  // save-all then exit
              case 12:                                               // untitled -> "Save drawing as:"
                  cadgui_feed_line(0, savePath.c_str()); break;      // feed the path (as the dialog would)
              case 24: {
                  bool wrote = (::access(savePath.c_str(), F_OK) == 0);
                  int req = g_exitRequests.load();
                  bool pass = wrote && (req >= 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi quitsave wrote=%d exitRequests=%d "
                      "(want file written and >=1, _QUIT _Y saved then exited) => %s\n",
                      wrote ? 1 : 0, req, pass ? "PASS" : "FAIL");
                  ::unlink(savePath.c_str());
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless LINE-options self-test (CADGUI_MDI_LINEOPTS): the LINE chain's Undo
    // option, driven through the LIVE command line (deferred-cadgui-line-chain-options).
    // Type LINE, place three points (two segments), feed the "Undo" keyword at the
    // command line (host-getpoint honours the initget option), then Enter to end;
    // the last segment must be gone, leaving ONE primitive. Proves the option keyword
    // feeds through the real command line, not only the test workspace.
    if (std::getenv("CADGUI_MDI_LINEOPTS")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "LINE"); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(10, 0); break;  // segment 1
              case 7:  g_mdiwins[0]->canvas->feedPoint(10, 10); break; // segment 2
              case 9:  cadgui_feed_line(0, "Undo"); break;            // remove segment 2
              case 11: cadgui_feed_line(0, ""); break;                // end the chain
              case 24: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi lineopts primsA=%zu "
                      "(want 1, LINE Undo removed the last segment) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless CIRCLE-options self-test (CADGUI_MDI_CIRCLEOPTS): the CIRCLE 3P
    // geometry, driven through the live command line. Type CIRCLE, feed the "3P"
    // keyword at the centre prompt, then three points on the circle; exactly ONE
    // circle (its circumcircle) must be drawn. Proves the geometry-option keyword
    // feeds through the real command line (deferred-cadgui-line-chain-options).
    if (std::getenv("CADGUI_MDI_CIRCLEOPTS")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "CIRCLE"); break;
              case 3:  cadgui_feed_line(0, "3P"); break;              // choose 3P
              case 5:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 7:  g_mdiwins[0]->canvas->feedPoint(10, 0); break;
              case 9:  g_mdiwins[0]->canvas->feedPoint(0, 10); break;
              case 24: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi circleopts primsA=%zu "
                      "(want 1, CIRCLE 3P drew the circumcircle) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless general-DIM self-test (CADGUI_MDI_DIM, feat-cadgui-interactive-dim-command
    // slice 5): draw a horizontal LINE, then run the interactive general DIM command,
    // pick the line (entsel at its midpoint) so DIM infers a linear dimension, pick the
    // dimension-line location, and RETURN to end the loop. The inferred dimension is an
    // associative DIMENSION whose *D block renders as several primitives, so the scene
    // grows past the one LINE -- proving the object-inference pick loop commits through
    // the engine command. Exercises +cadgui-dim-command+ end to end.
    if (std::getenv("CADGUI_MDI_DIM")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "LINE"); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(10, 0); break;
              case 7:  cadgui_feed_line(0, ""); break;             // end the LINE -> 1 prim
              case 9:  typ(0, "DIM"); break;
              case 11: g_mdiwins[0]->canvas->feedPoint(5, 0); break;  // entsel the line
              case 13: g_mdiwins[0]->canvas->feedPoint(5, 5); break;  // dimension-line location
              case 15: cadgui_feed_line(0, ""); break;             // RETURN ends the DIM loop
              case 30: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dim primsA=%zu "
                      "(want >1, DIM inferred a linear dimension from the line) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless DIM live-hover self-test (CADGUI_MDI_DIMHOVER, feat-cadgui-interactive-
    // dim-command slice 5): draw a line, start the general DIM command so its object
    // pick opens (*CADGUI-HOVER-INFER* set around the entsel), move the cursor over the
    // line (feedHover), and assert the live hover-highlight lit up on it DURING the pick
    // (dimHoverHit) -- the idle hover-highlight is otherwise suppressed while a command
    // reads input, so this proves the DIM-scoped re-enable works end to end.
    if (std::getenv("CADGUI_MDI_DIMHOVER")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "LINE"); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(10, 0); break;
              case 7:  cadgui_feed_line(0, ""); break;            // end the LINE -> 1 prim
              case 9:  typ(0, "DIM"); break;                      // opens the object pick
              case 11: g_mdiwins[0]->canvas->feedHover(5, 0); break;  // hover the line's midpoint
              case 13: {
                  bool pass = g_mdiwins[0]->canvas->dimHoverHit();
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dimhover dimHoverHit=%d "
                      "(want 1, DIM lit the live hover-highlight on the line during its object pick) => %s\n",
                      pass ? 1 : 0, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless DIM inferred-type hint self-test (CADGUI_MDI_DIMHINT, feat-cadgui-
    // interactive-dim-command slice 5): draw a LINE and a CIRCLE, start the general DIM
    // command, hover each object during the pick, and assert the inferred-type hint reads
    // "LINEAR" over the line and "DIAMETER" over the circle (cadgui-doc-infer-dim-type).
    if (std::getenv("CADGUI_MDI_DIMHINT")) {
        static int s = 0;
        static bool gotLinear = false, gotDiameter = false;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "(command \"LINE\" (list 0.0 0.0 0.0) (list 10.0 0.0 0.0) \"\")"); break;
              case 3:  typ(0, "(command \"CIRCLE\" (list 20.0 20.0 0.0) 5.0)"); break;
              case 5:  typ(0, "DIM"); break;                      // opens the object pick
              case 7:  g_mdiwins[0]->canvas->feedHover(5, 0); break;    // hover the line
              case 9:  gotLinear = (g_mdiwins[0]->canvas->dimHint() == "LINEAR"); break;
              case 11: g_mdiwins[0]->canvas->feedHover(20, 25); break;  // hover the circle
              case 13: gotDiameter = (g_mdiwins[0]->canvas->dimHint() == "DIAMETER"); break;
              case 15: {
                  bool pass = gotLinear && gotDiameter;
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dimhint linear=%d diameter=%d "
                      "(want both 1, DIM inferred-type hint over a line then a circle) => %s\n",
                      gotLinear ? 1 : 0, gotDiameter ? 1 : 0, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless DIM two-point (empty-space) start self-test (CADGUI_MDI_DIMTWOPOINT,
    // feat-cadgui-interactive-dim-command slice 5): with an EMPTY drawing, start the general
    // DIM command and click three points. The first click lands in empty space (no object
    // there -> nentselp nil), so it becomes the first extension-line origin of a linear
    // dimension; the second click is the second origin, the third the dimension-line
    // location. Assert a dimension was built (the canvas gains prims).
    if (std::getenv("CADGUI_MDI_DIMTWOPOINT")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "DIM"); break;                          // no objects -> empty-space picks
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;  // first extension-line origin
              case 5:  g_mdiwins[0]->canvas->feedPoint(10, 0); break; // second extension-line origin
              case 7:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;  // dimension-line location
              case 9:  cadgui_feed_line(0, ""); break;                // RETURN ends the DIM loop
              case 20: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > 1);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dimtwopoint primsA=%zu "
                      "(want >1, DIM built a linear dimension from two empty-space points) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless DIM per-object type-override self-test (CADGUI_MDI_DIMOVERRIDE, feat-cadgui-
    // interactive-dim-command slice 5): draw a diagonal LINE, start DIM, pick the line, type
    // the "Aligned" override keyword at the dimension-line prompt, then place it. Assert a
    // dimension was built -- the GUI form read the keyword (initget/getpoint) and fed it to
    // the engine DIM (apply command) without error. The aligned GEOMETRY of that exact token
    // sequence is asserted by the cador command-dim-line-aligned-override test.
    if (std::getenv("CADGUI_MDI_DIMOVERRIDE")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "(command \"LINE\" (list 0.0 0.0 0.0) (list 4.0 3.0 0.0) \"\")"); break;
              case 3:  typ(0, "DIM"); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(2, 1.5); break;   // pick the line (midpoint)
              case 7:  cadgui_feed_line(0, "Aligned"); break;           // the per-object override keyword
              case 9:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;    // dimension-line location
              case 11: cadgui_feed_line(0, ""); break;                  // RETURN ends the DIM loop
              case 22: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > 1);                                 // the line + the built dimension
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dimoverride primsA=%zu "
                      "(want >1, DIM accepted the Aligned override keyword and built a dimension) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless DIM Jogged-override self-test (CADGUI_MDI_DIMJOGGED, feat-cadgui-interactive-
    // dim-command slice 5): draw a CIRCLE, start DIM, pick the circle, type the "Jogged"
    // override, then pick the centre override, the dimension-line location and the jog point.
    // Assert a jogged dimension was built -- the GUI form read the extra two points and fed
    // the six-token sequence to the engine DIM (apply command). The jogged GEOMETRY is
    // asserted by the cador command-dim-circle-jogged-override test.
    if (std::getenv("CADGUI_MDI_DIMJOGGED")) {
        static int s = 0;
        QTimer t;
        auto typ = [](int w, const char *text) {
            g_mdiwins[w]->cmd->setText(text);
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  typ(0, "(command \"CIRCLE\" (list 0.0 0.0 0.0) 5.0)"); break;
              case 3:  typ(0, "DIM"); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(5, 0); break;    // pick the circle
              case 7:  cadgui_feed_line(0, "Jogged"); break;           // the Jogged override keyword
              case 9:  g_mdiwins[0]->canvas->feedPoint(5, 5); break;    // centre override
              case 11: g_mdiwins[0]->canvas->feedPoint(15, 0); break;   // dimension-line location
              case 13: g_mdiwins[0]->canvas->feedPoint(10, 5); break;   // jog location
              case 15: cadgui_feed_line(0, ""); break;                  // RETURN ends the DIM loop
              case 26: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > 1);                                 // the circle + the jogged dimension
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dimjogged primsA=%zu "
                      "(want >1, DIM Jogged read the two extra points and built a jogged dimension) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless QDIM Staggered self-test (CADGUI_MDI_QDIMSTAG, feat-cadgui-interactive-dim-
    // command slice 5): draw three end-to-end lines (stations 0,10,25,40) in doc A, run the
    // interactive :qdim action, select ALL in the selection loop, type the "Staggered" mode
    // at the position prompt, then pick the dimension-line position. Assert the primitive
    // count grew past the three source lines -- QDIM built the nested Staggered dimensions
    // through the GUI select-loop + mode-keyword + apply-command path. The exact centre-out
    // pairing and DIMDLI offsets are asserted by the cador command-qdim-staggered tests.
    if (std::getenv("CADGUI_MDI_QDIMSTAG")) {
        static int s = 0;
        static size_t pb = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  cv->feedPoint(0, 0); break;
              case 5:  cv->feedPoint(10, 0); break;            // line 1: (0,0)-(10,0)
              case 7:  line(0); break;
              case 9:  cv->feedPoint(10, 0); break;
              case 11: cv->feedPoint(25, 0); break;            // line 2: (10,0)-(25,0)
              case 13: line(0); break;
              case 15: cv->feedPoint(25, 0); break;
              case 17: cv->feedPoint(40, 0); break;            // line 3: (25,0)-(40,0)
              case 19:
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pb = g_mdidocs[0]->prims.size(); }
                  g_docInCommand[0].store(true);
                  eval_str("(clautolisp.cadgui:cadgui-workspace-invoke-action "
                           "*mdi-ws* (aref *mdi-docs* 0) :qdim)"); break;   // parks on select
              case 22: cv->feedLine("ALL"); break;             // select all three lines
              case 24: cv->feedLine(""); break;                // end the selection
              case 26: cv->feedLine("Staggered"); break;       // the mode keyword (getpoint)
              case 28: cv->feedPoint(0, 5); break;             // the dimension-line position
              case 36: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > pb);                       // staggered dimensions were drawn
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi qdimstag primsBefore=%zu primsAfter=%zu "
                      "(want after>before, QDIM Staggered built the nested dimensions) => %s\n",
                      pb, pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless QDIM Edit self-test (CADGUI_MDI_QDIMEDIT, feat-cadgui-interactive-dim-command
    // slice 5, the last item): draw three end-to-end lines (stations 0,10,25,40), run :qdim,
    // select ALL, choose Edit, pick near x=10 to remove that station (default Remove sub-mode),
    // eXit, then Continuous + place. The surviving 0,25,40 are dimensioned -> the primitive
    // count grows past the three source lines, so the GUI Edit path (select -> Edit sub-loop ->
    // remove pick -> eXit -> series mode -> apply-command) drove the engine end to end. The
    // exact edited geometry (which station drops, the resulting measurements) is asserted by the
    // cador command-qdim-edit-remove / -add tests.
    if (std::getenv("CADGUI_MDI_QDIMEDIT")) {
        static int s = 0;
        static size_t pb = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  cv->feedPoint(0, 0); break;
              case 5:  cv->feedPoint(10, 0); break;            // line 1: (0,0)-(10,0)
              case 7:  line(0); break;
              case 9:  cv->feedPoint(10, 0); break;
              case 11: cv->feedPoint(25, 0); break;            // line 2: (10,0)-(25,0)
              case 13: line(0); break;
              case 15: cv->feedPoint(25, 0); break;
              case 17: cv->feedPoint(40, 0); break;            // line 3: (25,0)-(40,0)
              case 19:
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pb = g_mdidocs[0]->prims.size(); }
                  g_docInCommand[0].store(true);
                  eval_str("(clautolisp.cadgui:cadgui-workspace-invoke-action "
                           "*mdi-ws* (aref *mdi-docs* 0) :qdim)"); break;   // parks on select
              case 22: cv->feedLine("ALL"); break;             // select all four stations' lines
              case 24: cv->feedLine(""); break;                // end the selection
              case 26: cv->feedLine("Edit"); break;            // enter the Edit sub-loop
              case 28: cv->feedPoint(10, 0); break;            // remove the station nearest x=10
              case 30: cv->feedLine("eXit"); break;            // leave Edit
              case 32: cv->feedLine("Continuous"); break;      // the series mode (getpoint keyword)
              case 34: cv->feedPoint(0, 5); break;             // the dimension-line position
              case 42: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa > pb);                       // dimensions over the edited set
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi qdimedit primsBefore=%zu primsAfter=%zu "
                      "(want after>before, QDIM Edit pruned a station and dimensioned the rest) => %s\n",
                      pb, pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless typed-keyword selection self-test (CADGUI_MDI_SELALL, slice 3f):
    // draw two lines in doc A, run ERASE (opening the object-selection loop), then
    // feed the typed keyword "ALL" + Enter. ALL maps to ssget "_X" and selects
    // every entity, so both lines are erased. Exercises the +cadgui-select-body+
    // ALL branch end to end.
    if (std::getenv("CADGUI_MDI_SELALL")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  cv->feedPoint(0, 0); break;
              case 5:  cv->feedPoint(1, 0); break;             // line 1: (0,0)-(1,0)
              case 7:  line(0); break;
              case 9:  cv->feedPoint(0, 2); break;
              case 11: cv->feedPoint(1, 2); break;             // line 2: (0,2)-(1,2)
              case 13:
                  g_docInCommand[0].store(true);               // as postDocAction(":erase") does
                  eval_str("(clautolisp.cadgui:cadgui-workspace-invoke-action "
                           "*mdi-ws* (aref *mdi-docs* 0) :erase)"); break;   // parks on select
              case 16: cv->feedLine("ALL"); break;             // typed keyword: select all
              case 18: cv->feedLine(""); break;                // close the selection
              case 24: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 0);                       // ALL erased both lines
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi selall primsA=%zu (want 0) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless box-selection self-test (CADGUI_MDI_BOXSEL): draw two short lines in
    // doc A, run ERASE (which opens the interactive object-selection loop), then
    // inject a REAL rubber-band drag over the whole view -- press left, move,
    // release right = a WINDOW box -- followed by Enter to close the selection. A
    // window box takes entities WHOLLY inside it, so both lines are erased. This
    // exercises the C++ gesture path end to end: MdiCanvas press/move/release ->
    // feedSelectGesture -> "W" + two world corners -> the select loop -> ERASE.
    if (std::getenv("CADGUI_MDI_BOXSEL")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto drag = [](int w, double x0, double y0, double x1, double y1) {
            QWidget *c = g_mdiwins[w]->canvas;
            QPointF a(x0, y0), mid((x0+x1)/2, (y0+y1)/2), b(x1, y1);
            QMouseEvent pr(QEvent::MouseButtonPress, a, c->mapToGlobal(a.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &pr);
            QMouseEvent mv(QEvent::MouseMove, mid, c->mapToGlobal(mid.toPoint()),
                           Qt::NoButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &mv);
            QMouseEvent rl(QEvent::MouseButtonRelease, b, c->mapToGlobal(b.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &rl);
        };
        auto enter = [](int w) {
            QWidget *c = g_mdiwins[w]->canvas;
            QKeyEvent k(QEvent::KeyPress, Qt::Key_Return, Qt::NoModifier);
            QApplication::sendEvent(c, &k);
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(1, 0); break;      // line 1: (0,0)-(1,0)
              case 7:  line(0); break;
              case 9:  g_mdiwins[0]->canvas->feedPoint(0, 2); break;
              case 11: g_mdiwins[0]->canvas->feedPoint(1, 2); break;      // line 2: (0,2)-(1,2)
              case 13:
                  g_docInCommand[0].store(true);                           // as postDocAction(":erase") does
                  eval_str("(clautolisp.cadgui:cadgui-workspace-invoke-action "
                           "*mdi-ws* (aref *mdi-docs* 0) :erase)"); break; // parks on select
              case 16: {                                                  // window box over the whole view
                  QWidget *c = g_mdiwins[0]->canvas;
                  drag(0, 30, 30, c->width() - 30.0, c->height() - 30.0); break;
              }
              case 18: enter(0); break;                                   // close the selection
              case 24: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 0);     // window box erased both lines
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi boxsel primsA=%zu (want 0) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless interactive-grip self-test (CADGUI_MDI_GRIP, slice 3c): draw a line
    // (0,0)-(10,0), click it (idle pick-first -> CLAL-PICK selects it, its grips
    // appear), then GRAB the (10,0) vertex grip and drag it to (10,5) -- a real
    // press-on-grip / move / release gesture through MdiCanvas. The drop feeds
    // CLAL-GRIPEDIT, which stretches that vertex, so the line's end point moves to
    // (10,5). Exercises the C++ hot-grip path (gripAtDev grab -> applyGripEdit) and
    // the CLAL-PICK / CLAL-GRIPEDIT engine commands end to end.
    if (std::getenv("CADGUI_MDI_GRIP")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto clickAt = [](int w, QPointF d) {              // a plain idle click (pick-first)
            QWidget *c = g_mdiwins[w]->canvas;
            QMouseEvent pr(QEvent::MouseButtonPress, d, c->mapToGlobal(d.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &pr);
            QMouseEvent rl(QEvent::MouseButtonRelease, d, c->mapToGlobal(d.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &rl);
        };
        auto gripDrag = [](int w, QPointF from, QPointF to) { // press-on-grip, move, release
            QWidget *c = g_mdiwins[w]->canvas;
            QPointF mid((from.x()+to.x())/2, (from.y()+to.y())/2);
            QMouseEvent pr(QEvent::MouseButtonPress, from, c->mapToGlobal(from.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &pr);
            QMouseEvent mv(QEvent::MouseMove, mid, c->mapToGlobal(mid.toPoint()),
                           Qt::NoButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &mv);
            QMouseEvent rl(QEvent::MouseButtonRelease, to, c->mapToGlobal(to.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &rl);
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  cv->feedPoint(0, 0); break;
              case 5:  cv->feedPoint(10, 0); break;        // line (0,0)-(10,0); doc returns idle
              case 8:  cv->ensureViewInit();               // stable world<->device mapping
                       clickAt(0, cv->view.toDev(5, 0)); break;   // pick-first: select the line
              case 14: {                                   // grab the (10,0) vertex grip, drag to (10,5)
                  size_t ng;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); ng = g_mdidocs[0]->grips.size(); }
                  if (ng == 0) { std::fprintf(stderr,
                      "cadgui-shell: --mdi grip: no grips after pick-first => FAIL\n"); _exit(1); }
                  gripDrag(0, cv->view.toDev(10, 0), cv->view.toDev(10, 5)); break;
              }
              case 20: {                                   // the end point must now be near (10,5)
                  std::vector<Prim> prims;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); prims = g_mdidocs[0]->prims; }
                  bool moved = false;
                  for (const Prim &pr : prims)
                      for (size_t i = 0; i + 1 < pr.pts.size(); i += 2)
                          if (std::abs(pr.pts[i] - 10.0) < 0.5 && std::abs(pr.pts[i+1] - 5.0) < 0.5)
                              moved = true;
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi grip: endpoint moved to (10,5)=%d => %s\n",
                      (int)moved, moved ? "PASS" : "FAIL");
                  _exit(moved ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless object-snap self-test (CADGUI_MDI_OSNAP, slice 3d): draw a
    // reference line (0,0)-(10,0), then start a second LINE and pick its first
    // point NEAR the (10,0) endpoint but off it (world 9.7,0.2). With OSMODE's
    // endpoint bit on (the factory default), the pick must snap exactly to
    // (10,0); the second point is (10,10). Asserts the second line ends at
    // (10,10) and that NO vertex sits at the unsnapped click (9.7,0.2) -- i.e.
    // the start was snapped to the endpoint, not taken raw.
    if (std::getenv("CADGUI_MDI_OSNAP")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto pressAt = [](int w, QPointF d) {              // a press that answers a getpoint
            QWidget *c = g_mdiwins[w]->canvas;
            QMouseEvent pr(QEvent::MouseButtonPress, d, c->mapToGlobal(d.toPoint()),
                           Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(c, &pr);
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  cv->feedPoint(0, 0); break;
              case 5:  cv->feedPoint(10, 0); break;        // reference line (0,0)-(10,0)
              case 8:  line(0); break;                     // 2nd LINE
              case 10: cv->ensureViewInit();               // stable world<->device mapping
                       pressAt(0, cv->view.toDev(9.7, 0.2)); break;   // near (10,0) -> snaps
              case 12: cv->feedPoint(10, 10); break;       // 2nd point (exact)
              case 14: { QKeyEvent k(QEvent::KeyPress, Qt::Key_Return, Qt::NoModifier);
                         QApplication::sendEvent(cv, &k); break; }    // end the chain
              case 20: {
                  std::vector<Prim> prims;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); prims = g_mdidocs[0]->prims; }
                  bool hasEnd = false, unsnapped = false;
                  for (const Prim &pr : prims)
                      for (size_t i = 0; i + 1 < pr.pts.size(); i += 2) {
                          if (std::abs(pr.pts[i]-10.0)<0.3 && std::abs(pr.pts[i+1]-10.0)<0.3) hasEnd = true;
                          if (std::abs(pr.pts[i]-9.7)<0.15 && std::abs(pr.pts[i+1]-0.2)<0.15) unsnapped = true;
                      }
                  bool pass = (hasEnd && !unsnapped);
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi osnap end(10,10)=%d unsnapped(9.7,0.2)=%d => %s\n",
                      (int)hasEnd, (int)unsnapped, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless dynamic-input self-test (CADGUI_MDI_DYNINPUT, slice 3e): set DYNMODE
    // to a distinctive value, then start a getpoint; while the document is parked
    // awaiting the point, assert the shell published that DYNMODE value per-doc
    // (g_docDynmode, via cadgui-doc-dynmode) -- the gate that decides whether the
    // in-canvas prompt box is drawn (bit 1) or the top-level fallback is used. The
    // box and the typed-text echo are visual; this checks the plumbing that drives
    // them. (The command-specific prompt TEXT does not yet flow through the MDI
    // park path -- see deferred-mdi-park-prompt-text.issue -- so the box shows the
    // generic prompt until that lands.)
    if (std::getenv("CADGUI_MDI_DYNINPUT")) {
        static int s = 0; static int capturedDyn = -1; static bool sawAwait = false;
        QTimer t;
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            MdiCanvas *cv = g_mdiwins[0]->canvas;
            if (s >= 3 && s <= 11) {                     // poll while the getpoint is parked
                if (g_docAwait[0].load()) { sawAwait = true; capturedDyn = g_docDynmode[0].load(); }
            }
            switch (s++) {
              case 1:
                g_mdiwins[0]->cmd->setText("(progn (setvar \"DYNMODE\" 1) (getpoint))");
                emit g_mdiwins[0]->cmd->returnPressed();
                break;
              case 12:
                cv->feedPoint(1, 1);                     // answer the getpoint
                break;
              case 16: {
                  bool pass = sawAwait && capturedDyn == 1;   // DYNMODE 1 published per-doc
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi dyninput await=%d dynmode=%d => %s\n",
                      (int)sawAwait, capturedDyn, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless fence/polygon LASSO self-test (CADGUI_MDI_LASSO): draw two short
    // lines in doc A, run ERASE (opening the object-selection loop), then inject a
    // real Shift+click POLYGON tracing a quad over the whole view, finished with
    // Enter, then Enter again to close the selection. A polygon enclosing both
    // lines erases them. This drives the C++ lasso gesture end to end: MdiCanvas
    // Shift-press -> lasso vertices -> feedLasso -> "WP"/"CP" + N points + "" ->
    // the select loop -> ERASE.
    if (std::getenv("CADGUI_MDI_LASSO")) {
        static int s = 0;
        QTimer t;
        auto line = [](int w) {
            g_mdiwins[w]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
            emit g_mdiwins[w]->cmd->returnPressed();
        };
        auto shiftclick = [](int w, double dx, double dy) {   // a Shift+left-click: lasso vertex
            QWidget *c = g_mdiwins[w]->canvas;
            QPointF d(dx, dy);
            QMouseEvent press(QEvent::MouseButtonPress, d, c->mapToGlobal(d.toPoint()),
                              Qt::LeftButton, Qt::LeftButton, Qt::ShiftModifier);
            QApplication::sendEvent(c, &press);
        };
        auto enter = [](int w) {
            QWidget *c = g_mdiwins[w]->canvas;
            QKeyEvent k(QEvent::KeyPress, Qt::Key_Return, Qt::NoModifier);
            QApplication::sendEvent(c, &k);
        };
        QObject::connect(&t, &QTimer::timeout, &app, [&] {
            QWidget *c = g_mdiwins[0]->canvas;
            switch (s++) {
              case 1:  line(0); break;
              case 3:  g_mdiwins[0]->canvas->feedPoint(0, 0); break;
              case 5:  g_mdiwins[0]->canvas->feedPoint(1, 0); break;      // line 1: (0,0)-(1,0)
              case 7:  line(0); break;
              case 9:  g_mdiwins[0]->canvas->feedPoint(0, 2); break;
              case 11: g_mdiwins[0]->canvas->feedPoint(1, 2); break;      // line 2: (0,2)-(1,2)
              case 13:
                  g_docInCommand[0].store(true);
                  eval_str("(clautolisp.cadgui:cadgui-workspace-invoke-action "
                           "*mdi-ws* (aref *mdi-docs* 0) :erase)"); break; // parks on select
              case 16: shiftclick(0, 30, 30); break;                      // polygon over the whole view
              case 18: shiftclick(0, c->width() - 30.0, 30); break;
              case 20: shiftclick(0, c->width() - 30.0, c->height() - 30.0); break;
              case 22: shiftclick(0, 30, c->height() - 30.0); break;
              case 24: enter(0); break;                                   // commit the lasso
              case 26: enter(0); break;                                   // close the selection
              case 32: {
                  size_t pa;
                  { std::lock_guard<std::mutex> g(g_mdidocs[0]->mutex); pa = g_mdidocs[0]->prims.size(); }
                  bool pass = (pa == 0);     // the polygon lasso erased both lines
                  std::fprintf(stderr,
                      "cadgui-shell: --mdi lasso primsA=%zu (want 0) => %s\n",
                      pa, pass ? "PASS" : "FAIL");
                  _exit(pass ? 0 : 1);
              }
              default: break;
            }
        });
        t.start(100);
        return app.exec();
    }

    // Headless: TYPE a LINE command in each window's command line (exercising the
    // real widget -> feed), then feed its two points; grab each window.
    static int step = 0;
    QTimer driver;
    QObject::connect(&driver, &QTimer::timeout, &app, [&] {
        switch (step++) {
          case 1: g_mdiwins[0]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
                  emit g_mdiwins[0]->cmd->returnPressed(); break;
          case 2: g_mdiwins[1]->cmd->setText("(command \"LINE\" (getpoint) (getpoint) \"\")");
                  emit g_mdiwins[1]->cmd->returnPressed(); break;
          case 3: g_mdiwins[0]->canvas->feedPoint(0, 0);  break;
          case 4: g_mdiwins[1]->canvas->feedPoint(0, 0);  break;
          case 5: g_mdiwins[0]->canvas->feedPoint(5, 5);  break;
          case 6: g_mdiwins[1]->canvas->feedPoint(9, 9);  break;
          case 7: eval_str("(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* (aref *mdi-docs* 0) :eof)"); break;
          case 8: eval_str("(clautolisp.cadgui:cadgui-doc-feed *mdi-ws* (aref *mdi-docs* 1) :eof)"); break;
          default: break;
        }
    });
    driver.start(25);
    QTimer watchdog; int ticks = 0;
    QObject::connect(&watchdog, &QTimer::timeout, &app, [&] {
        bool done = (step > 8) &&
            (eval_str("(if (clautolisp.cadgui:cadgui-workspace-all-finished-p *mdi-ws*) t nil)") != ECL_NIL);
        if (done || ++ticks > 500) {
            app.processEvents();
            bool ok = true; size_t total = 0;
            for (int i = 0; i < N; i++) {
                { std::lock_guard<std::mutex> g(g_mdidocs[i]->mutex); total += g_mdidocs[i]->prims.size(); }
                QPixmap pm = g_mdiwins[i]->canvas->grab();
                ok = ok && pm.save(QString::fromStdString(grabPrefix + (i==0?"-a.png":"-b.png")), "PNG");
            }
            std::fprintf(stderr, "cadgui-shell: --mdi done=%d; %zu prims across windows; saved %s\n",
                         done ? 1 : 0, total, ok ? "OK" : "FAIL");
            app.exit((done && ok && total == 2) ? 0 : 1);
        }
    });
    watchdog.start(20);
    return app.exec();
}

// Terminal C-c handling. With ECL_OPT_TRAP_SIGINT off (see boot_ecl_and_load)
// ECL does not turn SIGINT into a per-thread lisp interrupt -- that cured the
// lock/segfault crash -- but ECL's signal-handling thread still BLOCKS SIGINT in
// every thread, so a terminal C-c was simply ignored (the app had to be kill
// -9'd). So: install our own async-signal-safe handler that _exit()s straight to
// the OS -- deliberately skipping ECL/Qt/Boehm teardown, which is exactly the
// unwind that crashes when document threads are parked in a with-lock region --
// and UNBLOCK SIGINT in the main thread (which runs Qt's event loop) so the
// handler actually receives it. _exit(130) is the conventional "terminated by
// SIGINT" status and is async-signal-safe (no stdio/malloc/lisp).
#ifndef _WIN32
extern "C" void cadgui_sigint_handler(int) { _exit(130); }
#endif

static void install_sigint_quit() {
#ifndef _WIN32
    struct sigaction sa;
    std::memset(&sa, 0, sizeof sa);
    sa.sa_handler = cadgui_sigint_handler;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = 0;
    sigaction(SIGINT, &sa, nullptr);
    sigset_t set;
    sigemptyset(&set);
    sigaddset(&set, SIGINT);
    pthread_sigmask(SIG_UNBLOCK, &set, nullptr);   // deliver C-c to THIS thread
#endif
    // Windows: MinGW has no sigaction/pthread_sigmask; the console Ctrl-C default
    // (terminate) is acceptable for the offscreen/headless modes used here.
}

// Terminate skipping ECL's atexit teardown. cl_boot registers cl_shutdown via
// atexit; at a normal process exit it runs cl_shutdown -> dlclose while the
// cooperative-scheduler document threads are still alive (born parked on their
// mailboxes, never joined), and on macOS that unwind aborts in set_guard_page
// ("Unable to mprotect environment") -- the plain and open/close --mdi runs
// printed their PASS line then exited 134. Flushing stdio and _exit()ing hands
// the real status to the OS without running that teardown (same idiom as the
// SIGINT handler above and the --mdi repeat self-test). Only --render, which
// starts no runner thread, can still cl_shutdown() safely.
[[noreturn]] static void cadgui_exit_no_teardown(int rc) {
    std::fflush(nullptr);
    _exit(rc);
}

int main(int argc, char **argv) {
    std::string mode, file;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        if ((a == "--render" || a == "--demo" || a == "--mdidemo") && i + 1 < argc) {
            mode = a; file = argv[++i];
        } else if (a == "--mdi") {               // live multi-window; PREFIX => headless grab
            mode = a; if (i + 1 < argc) file = argv[++i];
        } else if (a == "--selftest" && i + 1 < argc) {
            // Named single-process self-test entry: --selftest NAME is the clean
            // alias for the env-gated mode CADGUI_MDI_<NAME>, run on the headless
            // --mdi path (a non-empty grab prefix => offscreen). The
            // run-cadgui-selftests runner script drives one per subprocess and
            // aggregates (cadgui-gui-nonregression-harness). The env vars stay as
            // aliases. Uppercase the name without <cctype> for portability.
            std::string name = argv[++i], var = "CADGUI_MDI_";
            for (char c : name) var += (c >= 'a' && c <= 'z') ? (char)(c - 32) : c;
            qputenv(var.c_str(), QByteArrayLiteral("1"));
            mode = "--mdi";
            if (file.empty()) file = "selftest";   // non-empty prefix => headless
        }
    }
    const bool offscreen = (mode == "--render" || mode == "--demo" || mode == "--mdidemo");
    if (offscreen) qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("offscreen"));

    // 1. ECL + the base scene, all on the main thread BEFORE any runner starts
    //    (no concurrency yet, so main may touch the model here).
    boot_ecl_and_load(argc, argv);
    install_sigint_quit();                        // terminal C-c -> clean _exit(130)

    if (mode == "--mdidemo") {                    // the multi-window path: the
        cadgui_exit_no_teardown(run_mdi_demo(file));  // driver + input are pure Lisp
    }
    if (mode == "--mdi") {                         // the LIVE multi-window app
        cadgui_exit_no_teardown(run_mdi_live(file)); // (file empty => live on a display)
    }

    eval_str("(clautolisp.cadgui:cadgui-start)");
    eval_str("(progn (clautolisp.cadgui:cadgui-add-line 0 0 60 0 :color 1)"
             "       (clautolisp.cadgui:cadgui-add-line 60 0 60 40 :color 2)"
             "       (clautolisp.cadgui:cadgui-add-line 60 40 0 40 :color 3)"
             "       (clautolisp.cadgui:cadgui-add-line 0 40 0 0 :color 4)"
             "       (clautolisp.cadgui:cadgui-add-circle 30 20 15 :color 5))");
    storeSnapshot(buildSnapshot());              // the first frame (still single-threaded)

    QApplication app(argc, argv);

    MainWindow win; win.resize(480, 420);
    g_canvas = win.canvas;
    win.canvas->zoomExtents();                   // fit to the base scene

    if (mode == "--render") {                    // static: no runner thread
        QPixmap pm = win.canvas->grab();
        bool ok = pm.save(QString::fromStdString(file), "PNG");
        std::fprintf(stderr, "cadgui-shell: --render %s = %s\n", file.c_str(), ok ? "OK" : "FAIL");
        cl_shutdown(); return ok ? 0 : 1;
    }

    // 2. From here the APPLICATION LISP owns the model, on its OWN thread.
    install_runner_hooks();
    start_runner();

    if (mode == "--demo") {
        // Headless validation of the MULTI-THREADED live path: post a getpoint-
        // driven command, then feed SYNTHETIC device clicks through the REAL
        // mousePressEvent (device->world->PointQueue) -- one per awaiting
        // episode -- and wait for the runner to publish the resulting snapshot.
        win.canvas->resize(480, 360);
        win.show();                              // give widgets geometry (offscreen)
        // 1) draw a LINE between two getpoint'd clicks; 2) (entsel) a third click
        //    ON that line -> it highlights (the selection overdraw). Both post
        //    through the action layer (:eval-command) -- the same route the live
        //    command line uses -- so the headless path validates exactly it.
        post_eval_command("(entmake (list (cons 0 \"LINE\") (cons 62 7)"
                          "               (cons 10 (getpoint)) (cons 11 (getpoint))))");
        post_eval_command("(entsel)");
        // clicks 0,1 are the line's endpoints; click 2 is its device midpoint,
        // which lies on the drawn segment, so entsel picks it.
        static const QPointF clicks[] = { QPointF(120, 120), QPointF(360, 250),
                                          QPointF(240, 185) };
        static const int nClicks = 3;
        static int clicksSent = 0;
        const size_t expectPrims = 6;            // 4 lines + circle + the new line

        // Send exactly one synthetic click per getpoint REQUEST, in order. We
        // gate on the runner's request COUNT (g_pointRequests), not on a
        // g_awaiting edge: the awaiting=false window between two getpoints is
        // sub-millisecond and a poll would miss it (that deadlocked click #2).
        QTimer feeder;
        QObject::connect(&feeder, &QTimer::timeout, win.canvas, [&win] {
            if (clicksSent >= nClicks) return;
            if (g_pointRequests.load() <= clicksSent) return;    // request not up yet
            QPointF d = clicks[clicksSent];
            CTRACE("feeder: sending click %d at dev %.0f,%.0f", clicksSent, d.x(), d.y());
            clicksSent++;
            QMouseEvent press(QEvent::MouseButtonPress, d, win.canvas->mapToGlobal(d.toPoint()),
                              Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            QApplication::sendEvent(win.canvas, &press);         // REAL handler
        });
        feeder.start(5);

        QTimer watchdog; int ticks = 0;
        QObject::connect(&watchdog, &QTimer::timeout, &app, [&] {
            Snapshot s = loadSnapshot();
            // Done when the line is drawn AND the entsel highlight is set (or
            // timeout). The selection overdraw is thus visible in the frame.
            bool ready = (s.prims.size() >= expectPrims && !s.selected.empty());
            if (ready || ++ticks > 600) {        // done or ~6s
                QPixmap pm = win.canvas->grab();
                bool ok = pm.save(QString::fromStdString(file), "PNG");
                std::fprintf(stderr, "cadgui-shell: --demo %s = %s; scene %zu prims, %zu selected\n",
                             file.c_str(), ok ? "OK" : "FAIL", s.prims.size(), s.selected.size());
                g_cmdQueue.put(Cmd{true, ""});   // tell the runner to exit
                app.exit((ok && ready) ? 0 : 1);
            }
        });
        watchdog.start(10);
        int rc = app.exec();                     // runner reaped
        cadgui_exit_no_teardown(rc);             // skip ECL atexit teardown (runner started)
    }

    // LIVE: a real interactive window; the app lisp runs on its own thread.
    win.setWindowTitle("cadgui");
    win.show();
    int rc = app.exec();
    g_cmdQueue.put(Cmd{true, ""});               // ask the runner to finish
    cadgui_exit_no_teardown(rc);                 // skip ECL atexit teardown (runner alive)
}
