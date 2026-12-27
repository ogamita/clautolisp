#pragma once
//
// What the functions that are for no form ask of the user or of the screen, such as
// dcl-MessageBox and dcl-GetScreenSize.

#include "sexp.hpp"

#include <QString>

#include <functional>

namespace clautolisp {

// Do what FUNCTION wants with ARGUMENTS, and call THEN, once, with what it returns:
// now, or when the user has closed the dialog. Return false when there is no such
// function.
bool askScreen(const QString& function, const SexpList& arguments,
               std::function<void(Sexp)> then);

} // namespace clautolisp
