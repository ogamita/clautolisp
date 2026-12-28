;;; render.el --- Export documentation without evaluating examples -*- lexical-binding: t; -*-
(require 'ox-latex)
(require 'ox-texinfo)
(setq org-export-use-babel nil
      org-export-with-broken-links t
      org-latex-compiler "xelatex")
(org-texinfo-export-to-texinfo)
(goto-char (point-min))
(dolist (line '("\\usepackage[margin=24mm]{geometry}"
                "\\usepackage{fvextra}"
                "\\DefineVerbatimEnvironment{verbatim}{Verbatim}{breaklines=true,fontsize=\\small}"
                "\\sloppy"))
  (insert "#+latex_header: " line "\n"))
(org-latex-export-to-latex)
