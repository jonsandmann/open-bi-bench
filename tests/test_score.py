"""Tests for the scorer (python -m openbibench.score --self-test runs these)."""
import os, sys, unittest
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from openbibench.score import score_rows, score_task, score_submission, normalize
from openbibench.tasks import load


def score(got, exp, task):
    return score_rows(got, exp["rows"], task)


def T(cols, types=None, **kw):
    t = {"id": "t", "columns": cols, **kw}
    if types:
        t["column_types"] = types
    return t


class ZeroRows(unittest.TestCase):  # item 1
    t = T(["city", "n", "m"], ["text", "count", "count"])

    def test_missing_zero_row_fails(self):
        exp = {"rows": [["a", 5, 1], ["b", 0, None]]}
        ok, why = score([["a", 5, 1]], exp, self.t)
        self.assertFalse(ok); self.assertIn("rows, expected", why)

    def test_extra_zero_row_fails(self):
        ok, _ = score([["a", 5, 1], ["z", 0, 0]], {"rows": [["a", 5, 1]]}, self.t)
        self.assertFalse(ok)

    def test_extra_blank_row_fails(self):
        ok, _ = score([["a", 5, 1], ["z", None, None]], {"rows": [["a", 5, 1]]}, self.t)
        self.assertFalse(ok)

    def test_zero_row_present_passes_blank_equals_zero_in_cell(self):
        exp = {"rows": [["a", 5, None], ["b", 0, None]]}
        self.assertTrue(score([["b", 0, 0], ["a", 5, 0]], exp, self.t)[0])

    def test_zero_row_with_wrong_label_fails(self):
        exp = {"rows": [["a", 5, 1], ["b", 0, 0]]}
        self.assertFalse(score([["a", 5, 1], ["c", 0, 0]], exp, self.t)[0])

    def test_strict_blank(self):
        t = dict(self.t, strict_blank=True)
        self.assertFalse(score([["a", None, 1]], {"rows": [["a", 0, 1]]}, t)[0])
        self.assertTrue(score([["a", None, 1]], {"rows": [["a", None, 1]]}, t)[0])


class Tolerance(unittest.TestCase):  # item 2
    def one(self, ty, got, exp, **kw):
        return score([[got]], {"rows": [[exp]]}, T(["v"], [ty], **kw))[0]

    def test_count_exact(self):
        self.assertTrue(self.one("count", 1234567.0, 1234567))
        self.assertFalse(self.one("count", 1234568, 1234567))  # old rel 1e-6 band let this pass

    def test_amount_cents(self):
        self.assertTrue(self.one("amount", 514395774560.004, 514395774560.0))
        self.assertFalse(self.one("amount", 514395774560.01, 514395774560.0))
        self.assertFalse(self.one("amount", 4776420000.0 + 4776, 4776420000.0))  # old band let this pass

    def test_fraction_tight(self):
        self.assertTrue(self.one("fraction", 0.1000004, 0.1))
        self.assertFalse(self.one("fraction", 0.104, 0.1))  # old abs 0.005 let this pass
        self.assertFalse(self.one("fraction", 10.0, 0.1))  # percent instead of fraction

    def test_number_relative(self):
        self.assertTrue(self.one("number", 12.34567890123456 + 1e-9, 12.34567890123456))
        self.assertFalse(self.one("number", 18.5063, 12.34567890123456))

    def test_override_by_column(self):
        self.assertTrue(self.one("number", 12.3941, 12.394117647, tolerance={"v": {"abs": 5.1e-5}}))

    def test_inferred_types(self):
        t = {"id": "t", "columns": ["k", "n", "x"]}  # no column_types: count for whole numbers, number otherwise
        self.assertFalse(score([["a", 101, 0.5]], {"rows": [["a", 100, 0.5]]}, t)[0])
        self.assertFalse(score([["a", 100, 0.5001]], {"rows": [["a", 100, 0.5]]}, t)[0])

    def test_text_and_date(self):
        t = T(["d", "s"], ["date", "text"])
        self.assertTrue(score([["2025-01-01T00:00:00", " ABC "]], {"rows": [["2025-01-01", "abc"]]}, t)[0])
        self.assertFalse(score([["2025-01-02T00:00:00", "abc"]], {"rows": [["2025-01-01", "abc"]]}, t)[0])


class Width(unittest.TestCase):  # item 3
    t = T(["k", "a", "b"], ["text", "count", "count"])

    def test_short_later_row_fails(self):
        ok, why = score([["A", 1, 2], ["B", 9]], {"rows": [["A", 1, 2], ["B", 9, 8]]}, self.t)
        self.assertFalse(ok); self.assertIn("row 1", why)

    def test_long_later_row_fails(self):
        ok, _ = score([["A", 1, 2], ["B", 9, 8, 7]], {"rows": [["A", 1, 2], ["B", 9, 8]]}, self.t)
        self.assertFalse(ok)

    def test_short_first_row_fails(self):
        self.assertFalse(score([["A", 1]], {"rows": [["A", 1, 2]]}, self.t)[0])

    def test_matching_is_one_to_one_and_order_free(self):
        # with a wide band, got row 0 fits both expected rows; a greedy match in expected order took it for the
        # first expected row and then failed the second. The assignment finds the right pairing.
        t = T(["v"], ["number"], tolerance={"v": {"abs": 0.05}})
        exp = {"rows": [[1.00], [1.06]]}
        self.assertTrue(score([[1.03], [0.98]], exp, t)[0])
        self.assertTrue(score([[0.98], [1.03]], exp, t)[0])
        # one result row can't fill two expected rows
        self.assertFalse(score([[1.0], [1.0]], {"rows": [[1.0], [2.0]]}, t)[0])

    def test_order_matters(self):
        t = dict(self.t, order_matters=True)
        exp = {"rows": [["A", 1, 2], ["B", 9, 8]]}
        self.assertTrue(score([["a", 1, 2], ["b", 9, 8]], exp, t)[0])
        self.assertFalse(score([["B", 9, 8], ["A", 1, 2]], exp, t)[0])


class Readings(unittest.TestCase):  # a question two careful analysts could read two ways: either reading passes
    t = T(["city", "n"], ["text", "count"], answers=[{"reading": "a", "rows": [["x", 1]]},
                                                      {"reading": "b", "rows": [["x", 1], ["y", None]]}])

    def test_either_reading_passes(self):
        self.assertEqual(score_task([["x", 1]], self.t), (True, "ok (a)"))
        self.assertEqual(score_task([["y", 0], ["x", 1]], self.t), (True, "ok (b)"))

    def test_wrong_fails_every_reading(self):
        ok, why = score_task([["x", 2]], self.t)
        self.assertFalse(ok); self.assertIn("a:", why); self.assertIn("b:", why)

    def test_reading_strict_blank_overrides_task(self):
        t = T(["city", "n"], ["text", "count"], answers=[{"reading": "blank", "rows": [["x", 1], ["y", None]], "strict_blank": True}])
        self.assertTrue(score_task([["x", 1], ["y", None]], t)[0])
        self.assertFalse(score_task([["x", 1], ["y", 0]], t)[0])


class Submissions(unittest.TestCase):
    t = {"one": dict(T(["v"], ["amount"]), id="one", model="m", answers=[{"reading": "r", "rows": [[10.0]]}]),
         "two": dict(T(["k", "v"], ["text", "count"]), id="two", model="m", answers=[{"reading": "r", "rows": [["a", 1], ["b", 2]]}])}

    def test_shapes(self):
        self.assertEqual(normalize(5), [[5]])
        self.assertEqual(normalize(["a", 1]), [["a", 1]])
        self.assertEqual(normalize({"rows": [[1]]}), [[1]])
        self.assertIsNone(normalize(None))

    def test_scalar_and_table(self):
        r = score_submission({"answers": {"one": 10.001, "two": [["B", 2], ["a", 1]]}}, self.t)
        self.assertEqual((r["passed"], r["total"]), (2, 2))

    def test_missing_and_malformed_are_wrong_not_crashes(self):
        r = score_submission({"answers": {"one": {"oops": 1}, "two": "nonsense", "zzz": 1}}, self.t)
        self.assertEqual(r["passed"], 0); self.assertEqual(r["unknown_task_ids"], ["zzz"])
        self.assertEqual(score_submission({}, self.t)["passed"], 0)


class PublicTasks(unittest.TestCase):
    """Every public task is well formed; each accepted reading passes against itself and each trap fails them all."""

    def test_tasks(self):
        tasks = load()
        for tid, t in tasks.items():
            for k in ("id", "model", "question", "columns", "column_types", "answers"):
                self.assertIn(k, t, tid)
            self.assertEqual(len(t["columns"]), len(t["column_types"]), tid)
            self.assertNotIn("heldout", t.get("split", "dev"), tid)
            for acc in t["answers"]:
                self.assertTrue(acc.get("sql"), (tid, acc["reading"]))
                self.assertTrue(score_task(acc["rows"], t)[0], (tid, acc["reading"]))
            for trap in t.get("traps", []):
                self.assertFalse(score_task(trap["rows"], t)[0], (tid, "trap", trap["reading"]))


if __name__ == "__main__":
    unittest.main(verbosity=1)
