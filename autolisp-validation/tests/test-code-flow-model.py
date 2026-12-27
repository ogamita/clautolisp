#!/usr/bin/env python3
import runpy
import unittest
from pathlib import Path

m = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/code-flow-model.py"))
S, Model, UNKNOWN, NIL = (m[k] for k in ("Sym", "Model", "UNKNOWN", "NIL"))


def f(op, *args):
    return (S(op), *args)


def q(x):
    return f("quote", x)


class FlowTest(unittest.TestCase):
    def test_quote_never_visits_payload(self):
        model = Model()
        payload = f("eval", S("x"))
        self.assertEqual(model.visit(q(payload)), payload)
        self.assertEqual(model.sinks, [])

    def test_constructed_code(self):
        model = Model()
        model.visit(f("setq", S("code"), f("list", q(S("print")), 42)))
        model.visit(f("eval", S("code")))
        self.assertEqual(model.sinks, [("EVAL", f("print", 42))])

    def test_unknown_sink(self):
        model = Model()
        model.visit(f("eval", S("external")))
        self.assertIs(model.sinks[-1][1], UNKNOWN)

    def test_defun_q_transform(self):
        model = Model()
        a, b = S("a"), S("b")
        model.visit(f("defun-q", S("g"), (a,), a))
        body = model.visit(f("defun-q-list-ref", q(S("g"))))
        self.assertEqual(body, ((a,), a))
        model.visit(f("defun-q-list-set", q(S("g")), f("append", q(body), q((b,)))))
        model.visit(f("g", 1))
        self.assertEqual(model.sinks[-1], ("INDIRECT", ((a,), a, b)))

    def test_cons_and_subst(self):
        model = Model()
        self.assertEqual(model.visit(f("cdr", f("cons", q(S("a")), q((S("b"),))))), (S("b"),))
        self.assertEqual(model.visit(f("subst", q(S("x")), q(S("a")), q((S("a"), S("b"))))), (S("x"), S("b")))

    def test_unknown_branch_and_invalidation(self):
        model = Model(bindings={S("x"): 2})
        model.visit(f("if", S("unknown"), f("setq", S("x"), 3)))
        self.assertIs(model.bindings[S("x")], UNKNOWN)
        self.assertEqual(model.sinks[0], ("UNKNOWN-BRANCH", UNKNOWN))

    def test_opaque_mutation(self):
        model = Model(bindings={S("x"): 2})
        model.visit(f("external-function"))
        self.assertIs(model.bindings[S("x")], UNKNOWN)
        self.assertIs(model.visit(f("list", 1, 2)), UNKNOWN)

    def test_budget(self):
        model = Model(budget=1)
        self.assertIs(model.visit(f("list", 1, 2)), UNKNOWN)

    def test_only_nil_is_false(self):
        model = Model()
        self.assertEqual(model.visit(f("if", 0, 1, 2)), 1)
        self.assertEqual(model.visit(f("if", NIL, 1, 2)), 2)
        self.assertEqual(model.visit(f("if", q(()), 1, 2)), 2)


if __name__ == "__main__":
    unittest.main()
