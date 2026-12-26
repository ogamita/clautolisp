;;; ENTMAKE of a HATCH whose group 98 announces a seed point that is not there crashes.
(vl-load-com)
(princ "\nbefore")
(entmake '((0 . "HATCH") (100 . "AcDbEntity") (100 . "AcDbHatch") (10 0.0 0.0 0.0) (210 0.0 0.0 1.0) (2 . "SOLID")
           (70 . 1) (71 . 0) (91 . 1) (92 . 3) (72 . 0) (73 . 1) (93 . 4)
           (10 0.0 0.0 0.0) (10 4.0 0.0 0.0) (10 4.0 4.0 0.0) (10 0.0 4.0 0.0) (97 . 0) (75 . 0) (76 . 1) (98 . 1)))
(princ "\nafter")
(princ)
