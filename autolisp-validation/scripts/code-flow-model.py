"""Finite, non-executing Phase 0 design oracle for code-value propagation.

Not the production analyzer. Tuples encode proper lists, Sym encodes symbols;
None is NIL. No source parsing, native calls, loading or Python/Lisp eval.
Unsupported transfer, unknown branch, or budget exhaustion loses precision.
"""
from dataclasses import dataclass


@dataclass(frozen=True)
class Sym:
    name: str

    def __post_init__(self):
        object.__setattr__(self, "name", self.name.upper())


@dataclass(frozen=True)
class Pair:
    car: object
    cdr: object


UNKNOWN = object()
NIL = None


def proper(value):
    return value is NIL or isinstance(value, tuple)


def items(value):
    return () if value is NIL else value


def normalized(values):
    return tuple(values) or NIL


def cons(a, d):
    if a is UNKNOWN or d is UNKNOWN:
        return UNKNOWN
    return (a,) + items(d) if proper(d) else Pair(a, d)


def callable_list(value):
    return (isinstance(value, tuple) and len(value) >= 2
            and proper(value[0]) and all(isinstance(x, Sym) for x in items(value[0])))


class Model:
    def __init__(self, budget=256, bindings=None):
        self.budget = budget
        self.bindings = dict(bindings or {})
        self.sinks = []
        self.opaque_state = False

    def opaque(self):
        # Opaque calls may mutate arbitrary dynamic/global bindings.
        self.bindings = {k: UNKNOWN for k in self.bindings}
        self.opaque_state = True
        return UNKNOWN

    def visit(self, form, depth=0):
        self.budget -= 1
        if self.budget < 0 or depth > 64:
            return self.opaque()
        def visit(x):
            return self.visit(x, depth + 1)
        if isinstance(form, Sym):
            if form.name == "NIL":
                return NIL
            if form.name == "T":
                return form
            return self.bindings.get(form, UNKNOWN)
        if not isinstance(form, tuple):
            return form
        if not form:
            return NIL
        op, *args = form
        if not isinstance(op, Sym):
            return self.opaque()
        name = op.name
        if name == "QUOTE" and len(args) == 1:
            return args[0]
        if name == "PROGN":
            result = NIL
            for arg in args:
                result = visit(arg)
            return result
        if name == "SETQ" and len(args) % 2 == 0:
            result = NIL
            for key, arg in zip(args[::2], args[1::2]):
                if not isinstance(key, Sym) or key.name in ("NIL", "T"):
                    return self.opaque()
                result = visit(arg)
                self.bindings[key] = result
            return result
        if name == "IF" and len(args) in (2, 3):
            cond = visit(args[0])
            if cond is UNKNOWN:
                # The model does not enumerate branches; never skip them
                # as though no executable sink could occur.
                self.sinks.append(("UNKNOWN-BRANCH", UNKNOWN))
                return self.opaque()
            return visit(args[1]) if cond is not NIL and cond != () else visit(args[2]) if len(args) == 3 else NIL
        if name == "DEFUN-Q" and len(args) >= 3 and isinstance(args[0], Sym):
            value = tuple(args[1:])
            if not callable_list(value):
                return self.opaque()
            self.bindings[args[0]] = value
            return args[0]
        # An admissible pure transfer is selected by explicit spelling, only
        # while no prior assignment has shadowed its single-cell binding.
        if op in self.bindings and name not in ("DEFUN-Q", "SETQ", "IF", "QUOTE", "PROGN"):
            value = self.bindings[op]
            for arg in args:
                visit(arg)
            self.sinks.append(("INDIRECT", value if callable_list(value) else UNKNOWN))
            return self.opaque()
        vals = [visit(x) for x in args]
        if self.opaque_state:
            self.sinks.append(("OPAQUE-CALL", UNKNOWN))
            return self.opaque()
        if name == "EVAL" and len(vals) == 1:
            self.sinks.append(("EVAL", vals[0]))
            # Record candidate executable form; do not execute or infer result.
            return self.opaque()
        if name == "DEFUN-Q-LIST-REF" and len(vals) == 1 and isinstance(vals[0], Sym):
            value = self.bindings.get(vals[0], UNKNOWN)
            return value if callable_list(value) or value is UNKNOWN else NIL
        if name == "DEFUN-Q-LIST-SET" and len(vals) == 2 and isinstance(vals[0], Sym):
            if not callable_list(vals[1]):
                return self.opaque()
            self.bindings[vals[0]] = vals[1]
            return vals[0]
        if any(v is UNKNOWN for v in vals):
            return UNKNOWN if name in ("LIST", "CONS", "APPEND", "CAR", "CDR", "SUBST") else self.opaque()
        if name == "LIST":
            return normalized(vals)
        if name == "CONS" and len(vals) == 2:
            return cons(*vals)
        if name == "APPEND" and all(proper(v) for v in vals):
            return normalized(x for v in vals for x in items(v))
        if name in ("CAR", "CDR") and len(vals) == 1:
            v = vals[0]
            if v is NIL:
                return NIL
            if isinstance(v, Pair):
                return v.car if name == "CAR" else v.cdr
            if isinstance(v, tuple):
                return v[0] if name == "CAR" else normalized(v[1:])
            return UNKNOWN
        if name == "SUBST" and len(vals) == 3 and proper(vals[2]):
            new, old, seq = vals
            # The prototype handles only symbol equality; target numeric,
            # structural and floating equality remain an explicit gap.
            if isinstance(old, Sym) and all(isinstance(x, Sym) for x in items(seq)):
                return normalized(new if x == old else x for x in items(seq))
            return UNKNOWN
        self.sinks.append(("OPAQUE-CALL", UNKNOWN))
        return self.opaque()
