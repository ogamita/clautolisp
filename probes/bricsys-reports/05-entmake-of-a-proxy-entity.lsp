;;; ENTMAKE of an ACAD_PROXY_ENTITY crashes.
(vl-load-com)
(princ "\nbefore")
(entmake '((0 . "ACAD_PROXY_ENTITY") (100 . "AcDbEntity")))
(princ "\nafter")
(princ)
