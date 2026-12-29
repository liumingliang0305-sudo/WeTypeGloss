import unittest
from collections import defaultdict

from dictionary import alternatives, choose, collect


class RankingTests(unittest.TestCase):
    def test_keeps_secondary_senses_and_verb_particles(self):
        self.assertEqual(list(alternatives("to register; to log in (computing)")),
                         [(0, "register"), (1, "log in")])
        self.assertEqual(list(alternatives("traditional Chinese medicine (CL:服[fu4])")),
                         [(0, "traditional Chinese medicine")])
        self.assertEqual(list(alternatives("see 其他[qi2 ta1]")), [])
        self.assertEqual(list(alternatives("to see a doctor")), [(0, "see a doctor")])

    def test_frequency_breaks_tie_without_inventing_a_translation(self):
        options = {"alpha": {"CC-CEDICT": 10}, "beta": {"CC-CEDICT": 9}}
        self.assertEqual(choose(options, {}), "alpha")
        self.assertEqual(choose(options, {"other": 1, "beta": 400}), "beta")
        options["alpha"]["Wiktionary"] = 8
        self.assertEqual(choose(options, {"beta": 400}), "alpha")

    def test_same_source_does_not_count_as_agreement(self):
        choices = defaultdict(dict)
        collect(choices, "测试", "to test; to test", "CC-CEDICT", 10)
        self.assertEqual(choices["测试"], {"test": {"CC-CEDICT": 10}})


if __name__ == "__main__":
    unittest.main()
