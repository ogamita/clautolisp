(in-package #:clautolisp.cador)

;;;; Built-in single-stroke vector font for SHX-style text.
;;;;
;;;; deferred-cadgui-text-hatch-rendering: a text style whose font is an SHX
;;;; (stroke) font -- the AutoCAD / BricsCAD default "txt" among them -- is drawn
;;;; as strokes, not filled TTF glyphs. We have no .shx files (they are vendor
;;;; binaries), so the strokes come from the public-domain Hershey "futural"
;;;; (single-stroke Roman) font, which closely matches a CAD stroke font. Each
;;;; glyph decodes to a list of polylines in normalized units (cap height 1,
;;;; baseline 0, X from 0 rightward, Y up); the scene view turns them into world
;;;; (:POLYLINE ...) items so they inherit the colour / lineweight / linetype
;;;; plumbing for free (as cadgui-3 slice 3g set up). Source: Hershey futural.jhf
;;;; (James Hershey / US NBS, public domain), ASCII 32.. in order.

(defun %stroke-decode-record (rec)
  "Decode one Hershey .jhf record REC into (values STROKES ADVANCE). STROKES is a
list of polylines (each a list of (X . Y) double-float points) and ADVANCE the pen
advance, both in normalized units: cap height 1, baseline 0, X from 0, Y up. The
record is id[5] count[3] then 2-char coordinate pairs (char - #\\R); the first pair
is the (left . right) bounds and \" R\" is a pen-up (start a new polyline)."
  (let* ((m (length rec))
         (base (char-code #\R))
         (left 0) (right 0) (firstp t)
         (strokes '()) (cur '()))
    (when (> m 8)
      (loop for i from 8 below (1- m) by 2
            for a = (char rec i)
            for b = (char rec (1+ i))
            do (cond
                 (firstp (setf left (- (char-code a) base)
                               right (- (char-code b) base) firstp nil))
                 ((and (char= a #\Space) (char= b #\R))
                  (when cur (push (nreverse cur) strokes) (setf cur '())))
                 (t (push (cons (- (char-code a) base) (- (char-code b) base)) cur)))))
    (when cur (push (nreverse cur) strokes))
    (setf strokes (nreverse strokes))
    (let ((s (/ 1.0d0 21.0d0)))
      (values (mapcar (lambda (stroke)
                        (mapcar (lambda (p)
                                  (cons (* (- (car p) left) s)
                                        (* (- 9 (cdr p)) s)))
                                stroke))
                      strokes)
              (* (- right left) s)))))

(defparameter *stroke-font-records*
  (vector
   "12345  1JZ"
   "12345  9MWRFRT RRYQZR[SZRY"
   "12345  6JZNFNM RVFVM"
   "12345 12H]SBLb RYBRb RLOZO RKUYU"
   "12345 27H\\PBP_ RTBT_ RYIWGTFPFMGKIKKLMMNOOUQWRXSYUYXWZT[P[MZKX"
   "12345 32F^[FI[ RNFPHPJOLMMKMIKIIJGLFNFPGSHVHYG[F RWTUUTWTYV[X[ZZ[X[VYTWT"
   "12345 35E_\\O\\N[MZMYNXPVUTXRZP[L[JZIYHWHUISJRQNRMSKSIRGPFNGMIMKNNPQUXWZY[[[\\Z\\Y"
   "12345  8MWRHQGRFSGSIRKQL"
   "12345 11KYVBTDRGPKOPOTPYR]T`Vb"
   "12345 11KYNBPDRGTKUPUTTYR]P`Nb"
   "12345  9JZRLRX RMOWU RWOMU"
   "12345  6E_RIR[ RIR[R"
   "12345  8NVSWRXQWRVSWSYQ["
   "12345  3E_IR[R"
   "12345  6NVRVQWRXSWRV"
   "12345  3G][BIb"
   "12345 18H\\QFNGLJKOKRLWNZQ[S[VZXWYRYOXJVGSFQF"
   "12345  5H\\NJPISFS["
   "12345 15H\\LKLJMHNGPFTFVGWHXJXLWNUQK[Y["
   "12345 16H\\MFXFRNUNWOXPYSYUXXVZS[P[MZLYKW"
   "12345  7H\\UFKTZT RUFU["
   "12345 18H\\WFMFLOMNPMSMVNXPYSYUXXVZS[P[MZLYKW"
   "12345 24H\\XIWGTFRFOGMJLOLTMXOZR[S[VZXXYUYTXQVOSNRNOOMQLT"
   "12345  6H\\YFO[ RKFYF"
   "12345 30H\\PFMGLILKMMONSOVPXRYTYWXYWZT[P[MZLYKWKTLRNPQOUNWMXKXIWGTFPF"
   "12345 24H\\XMWPURRSQSNRLPKMKLLINGQFRFUGWIXMXRWWUZR[P[MZLX"
   "12345 12NVROQPRQSPRO RRVQWRXSWRV"
   "12345 14NVROQPRQSPRO RSWRXQWRVSWSYQ["
   "12345  4F^ZIJRZ["
   "12345  6E_IO[O RIU[U"
   "12345  4F^JIZRJ["
   "12345 21I[LKLJMHNGPFTFVGWHXJXLWNVORQRT RRYQZR[SZRY"
   "12345 56E`WNVLTKQKOLNMMPMSNUPVSVUUVS RQKOMNPNSOUPV RWKVSVUXVZV\\T]Q]O\\L[JYHWGTFQFNGLHJJILHOHRIUJWLYNZQ[T[WZYYZX RXKWSWUXV"
   "12345  9I[RFJ[ RRFZ[ RMTWT"
   "12345 24G\\KFK[ RKFTFWGXHYJYLXNWOTP RKPTPWQXRYTYWXYWZT[K["
   "12345 19H]ZKYIWGUFQFOGMILKKNKSLVMXOZQ[U[WZYXZV"
   "12345 16G\\KFK[ RKFRFUGWIXKYNYSXVWXUZR[K["
   "12345 12H[LFL[ RLFYF RLPTP RL[Y["
   "12345  9HZLFL[ RLFYF RLPTP"
   "12345 23H]ZKYIWGUFQFOGMILKKNKSLVMXOZQ[U[WZYXZVZS RUSZS"
   "12345  9G]KFK[ RYFY[ RKPYP"
   "12345  3NVRFR["
   "12345 11JZVFVVUYTZR[P[NZMYLVLT"
   "12345  9G\\KFK[ RYFKT RPOY["
   "12345  6HYLFL[ RL[X["
   "12345 12F^JFJ[ RJFR[ RZFR[ RZFZ["
   "12345  9G]KFK[ RKFY[ RYFY["
   "12345 22G]PFNGLIKKJNJSKVLXNZP[T[VZXXYVZSZNYKXIVGTFPF"
   "12345 14G\\KFK[ RKFTFWGXHYJYMXOWPTQKQ"
   "12345 25G]PFNGLIKKJNJSKVLXNZP[T[VZXXYVZSZNYKXIVGTFPF RSWY]"
   "12345 17G\\KFK[ RKFTFWGXHYJYLXNWOTPKP RRPY["
   "12345 21H\\YIWGTFPFMGKIKKLMMNOOUQWRXSYUYXWZT[P[MZKX"
   "12345  6JZRFR[ RKFYF"
   "12345 11G]KFKULXNZQ[S[VZXXYUYF"
   "12345  6I[JFR[ RZFR["
   "12345 12F^HFM[ RRFM[ RRFW[ R\\FW["
   "12345  6H\\KFY[ RYFK["
   "12345  7I[JFRPR[ RZFRP"
   "12345  9H\\YFK[ RKFYF RK[Y["
   "12345 12KYOBOb RPBPb ROBVB RObVb"
   "12345  3KYKFY^"
   "12345 12KYTBTb RUBUb RNBUB RNbUb"
   "12345  6JZRDJR RRDZR"
   "12345  3I[Ib[b"
   "12345  8NVSKQMQORPSORNQO"
   "12345 18I\\XMX[ RXPVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345 18H[LFL[ RLPNNPMSMUNWPXSXUWXUZS[P[NZLX"
   "12345 15I[XPVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345 18I\\XFX[ RXPVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345 18I[LSXSXQWOVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345  9MYWFUFSGRJR[ ROMVM"
   "12345 23I\\XMX]W`VaTbQbOa RXPVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345 11I\\MFM[ RMQPNRMUMWNXQX["
   "12345  9NVQFRGSFREQF RRMR["
   "12345 12MWRFSGTFSERF RSMS^RaPbNb"
   "12345  9IZMFM[ RWMMW RQSX["
   "12345  3NVRFR["
   "12345 19CaGMG[ RGQJNLMOMQNRQR[ RRQUNWMZM\\N]Q]["
   "12345 11I\\MMM[ RMQPNRMUMWNXQX["
   "12345 18I\\QMONMPLSLUMXOZQ[T[VZXXYUYSXPVNTMQM"
   "12345 18H[LMLb RLPNNPMSMUNWPXSXUWXUZS[P[NZLX"
   "12345 18I\\XMXb RXPVNTMQMONMPLSLUMXOZQ[T[VZXX"
   "12345  9KXOMO[ ROSPPRNTMWM"
   "12345 18J[XPWNTMQMNNMPNRPSUTWUXWXXWZT[Q[NZMX"
   "12345  9MYRFRWSZU[W[ ROMVM"
   "12345 11I\\MMMWNZP[S[UZXW RXMX["
   "12345  6JZLMR[ RXMR["
   "12345 12G]JMN[ RRMN[ RRMV[ RZMV["
   "12345  6J[MMX[ RXMM["
   "12345 10JZLMR[ RXMR[P_NaLbKb"
   "12345  9J[XMM[ RMMXM RM[X["
   "12345 40KYTBRCQDPFPHQJRKSMSOQQ RRCQEQGRISJTLTNSPORSTTVTXSZR[Q]Q_Ra RQSSUSWRYQZP\\P^Q`RaTb"
   "12345  3NVRBRb"
   "12345 40KYPBRCSDTFTHSJRKQMQOSQ RRCSESGRIQJPLPNQPURQTPVPXQZR[S]S_Ra RSSQUQWRYSZT\\T^S`RaPb"
   "12345 24F^IUISJPLONOPPTSVTXTZS[Q RISJQLPNPPQTTVUXUZT[Q[O"
   "12345 35JZJFJ[K[KFLFL[M[MFNFN[O[OFPFP[Q[QFRFR[S[SFTFT[U[UFVFV[W[WFXFX[Y[YFZFZ["
  )
  "Hershey futural (single-stroke Roman) glyph records, ASCII 32.. in order.")

(defparameter *stroke-glyphs*
  (let ((v (make-array (length *stroke-font-records*))))
    (dotimes (i (length *stroke-font-records*) v)
      (multiple-value-bind (strokes adv) (%stroke-decode-record (aref *stroke-font-records* i))
        (setf (aref v i) (cons strokes adv)))))
  "ASCII-32-indexed cache of (STROKES . ADVANCE) decoded from *stroke-font-records*.")

(defun %stroke-char-glyph (ch)
  "(values STROKES ADVANCE) for character CH in normalized stroke units; a
character outside ASCII 32..126 falls back to the space advance and no strokes."
  (let ((code (char-code ch)))
    (if (<= 32 code 126)
        (let ((g (aref *stroke-glyphs* (- code 32))))
          (values (car g) (cdr g)))
        (values nil (cdr (aref *stroke-glyphs* 0))))))
