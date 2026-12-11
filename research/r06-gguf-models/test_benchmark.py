#!/usr/bin/env python3
"""Self-checks for the scoring and parsing in benchmark.py (no model needed)."""

import unittest

import benchmark as b


class Scoring(unittest.TestCase):
    def test_normalize_strips_quotes_and_spaces(self):
        self.assertEqual(b.normalize('  "Hola  mundo."\n'), "Hola mundo.")
        self.assertEqual(b.normalize("«Hola.»"), "Hola.")

    def test_lang_of(self):
        self.assertEqual(b.lang_of("The report is ready for the team."), "en")
        self.assertEqual(b.lang_of("El informe está listo para la reunión."), "es")

    def test_error_case(self):
        case = {"kind": "error", "input": "He go home.", "references": ["He goes home."]}
        self.assertEqual(b.score(case, "He goes home.")["exact"], True)
        self.assertEqual(b.score(case, "He go home.")["missed"], True)
        self.assertEqual(b.score(case, "He went home.")["exact"], False)

    def test_clean_case_counts_false_changes(self):
        case = {"kind": "clean", "input": "Solo necesito cinco minutos.", "references": []}
        self.assertFalse(b.score(case, " Solo necesito cinco minutos. ")["changed"])
        self.assertTrue(b.score(case, "Sólo necesito cinco minutos.")["changed"])

    def test_rewrite_case(self):
        case = {"kind": "rewrite", "lang": "es", "keep": ["lunes"], "references": ["Es el lunes."],
                "input": "La reunión que estaba prevista se ha trasladado al lunes por la mañana."}
        self.assertTrue(b.score(case, "La reunión se ha trasladado al lunes.")["ok"])
        self.assertFalse(b.score(case, "The meeting was moved to Monday.")["ok"])

    def test_parse_time_stats(self):
        text = "  1084768256  maximum resident set size\n   233391712  peak memory footprint\n"
        self.assertEqual(b.parse_time_stats(text),
                         {"max_rss_bytes": 1084768256, "peak_footprint_bytes": 233391712})

    def test_eval_set_is_well_formed(self):
        cases = b.load_cases()
        self.assertEqual(len({c["id"] for c in cases}), len(cases))
        for c in cases:
            self.assertIn(c["lang"], ("en", "es"))
            self.assertIn(c["task"], b.PROMPTS)
            if c["kind"] == "clean":
                self.assertEqual(c["references"], [c["input"]])
            if c["kind"] == "error":
                self.assertNotIn(c["input"], c["references"])
            if c["kind"] == "rewrite":
                self.assertTrue(all(k in c["input"] for k in c["keep"]))
                self.assertEqual(b.lang_of(c["input"]), c["lang"])

    def test_models_manifest(self):
        for m in b.load_models():
            self.assertRegex(m["sha256"], r"^[0-9a-f]{64}$")
            self.assertRegex(m["revision"], r"^[0-9a-f]{40}$")
            self.assertEqual(m["license"], "Apache-2.0")


if __name__ == "__main__":
    unittest.main()
