;;;; -*- mode:lisp; coding:utf-8 -*-
;;;; autocad 2022 fr_FR: the words of values, MEASURED by giving them to -COLOR (and ByLayer, ByBlock to CHPROP's
;;;; linetype and lineweight) in accoreconsole and reading CECOLOR (2026-12-25). (INTERNATIONAL . LOCAL).
;;;; and to OSNAP and seeing the point.
;;;; BYLAYER and BYBLOCK are taken in English too; RED and GREEN are not, only after an underscore.
(:AUTOCAD 2022 "fr_FR"
 ("_-COLOR"
  ("RED" . "ROUGE")
  ("YELLOW" . "JAUNE")
  ("GREEN" . "VERT")
  ("CYAN" . "CYAN")
  ("BLUE" . "BLEU")
  ("MAGENTA" . "MAGENTA")
  ("WHITE" . "BLANC")
  ("BYLAYER" . "DUCALQUE")
  ("BYBLOCK" . "DUBLOC"))
 ;; both words end the command there, alike; CLore stands in the prompt of the arcs. O for ELLIPSE's rOtation is refused, whatever the prompt shows
 ("_UCS"
  ("Previous" . "Précédent"))
 ("_PLINE"
  ("CLose" . "CLore"))
 ;; the function OSNAP, which refuses END, MID, NEA and NON; INSertion, NODe, APParent, PARallel and EXTension were not found
 ("_-OSNAP"
  ("ENDpoint" . "EXTrémité")
  ("MIDpoint" . "MILieu")
  ("CENter" . "CENtre")
  ("QUAdrant" . "QUAdrant")
  ("INTersection" . "INTersection")
  ("PERpendicular" . "PERpendiculaire")
  ("TANgent" . "TANgente")
  ("NEArest" . "PROche")
  ("NONe" . "AUCun")))
