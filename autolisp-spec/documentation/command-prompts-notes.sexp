;; Notes for commands the 2026-12-18 AutoCAD 2022 (fr) accoreconsole capture
;; could not drive (read by scripts/command-prompts-to-sexp.py).
(:name "MATCHPROP" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "Unknown in accoreconsole: _MATCHPROP answers Commande inconnue \"MATCHPROP\" (a GUI-only command headless).")
(:name "XPLODE" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "Unknown in accoreconsole: _XPLODE answers Commande inconnue (an Express Tools command; Express Tools do not load headless).")
(:name "SETBYLAYER" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "Unknown in accoreconsole: _SETBYLAYER answers Commande inconnue.")
(:name "TRACE" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "In AutoCAD 2022 _TRACE is the Trace (cloud markup) feature, not the legacy wide-line TRACE: it answers \"Connectez-vous à votre compte Autodesk pour utiliser la commande Tracé.\" and ends; _-TRACE is unknown. The legacy TRACE prompts are not reachable from the command line there.")
(:name "TEXT" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "After the rotation angle the next prompt is the text line itself, which takes a typed (...) literally, so it is not captured by this method.")
(:name "MTEXT" :product "AutoCAD 2022 (fr), accoreconsole" :date "2026-12-18"
 :note "After the opposite corner the next prompts are the text lines (an empty line ends), which take a typed (...) literally, so they are not captured by this method.")
