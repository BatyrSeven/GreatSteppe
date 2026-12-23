"""Run with python -B tests/test_campaign_text.py (stdlib only)."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import campaign_text as catalog


class CampaignText(unittest.TestCase):
    def setUp(self):
        self.key = ("story.toll.voice", "Купец из {site}")
        self.entries = {self.key: {"a:5"}, ("", "Открыть F3"): {"b:10"},
                        ("", "Коней %d   ·   Цена %+d %%"): {"a:6"}}
        self.po = catalog.template(self.entries)

    def test_untranslated(self):
        self.assertEqual(catalog.lint(self.entries, self.po), (3, 0))

    def test_translated(self):
        data = self.po.replace('msgid "Открыть F3"\nmsgstr ""', 'msgid "Открыть F3"\nmsgstr "Open F3"')
        data = data.replace('msgid "Купец из {site}"\nmsgstr ""',
                            'msgid "Купец из {site}"\nmsgstr "A trader "\n"from {site}"')
        self.assertEqual(catalog.lint(self.entries, data), (3, 2))

    def test_skips_fuzzy(self):
        self.assertEqual(catalog.lint(self.entries, '#, fuzzy\nmsgid "Открыть F3"\nmsgstr "?"'), (1, 0))

    def test_date_and_credits_do_not_replace_keys(self):
        self.assertFalse(catalog.FORMAT.findall("10 % of annual revenue"))
        self.assertEqual(catalog.FORMAT.findall("%02d, %.1f"), ["%02d", "%.1f"])

    def test_rejects_unsafe_translation(self):
        cases = [
            'msgid "Открыть F3"\nmsgstr "Open F4"',
            'msgid "Открыть F3"\nmsgstr "  "',
            'msgid "Купец из {site}"\nmsgstr "Trader from {site}"',  # missing context
            'msgctxt "story.toll.voice"\nmsgid "Купец из {site}"\nmsgstr "Trader"',
            'msgid "Коней %d   ·   Цена %+d %%"\nmsgstr "Horses %d   ·   Price %d %%"',
            'msgid "Коней %d   ·   Цена %+d %%"\nmsgstr "Horses %d   ·   Price %+d %"',
            'msgid "Открыть F3"\nmsgstr[0] "Open F3"',
            'msgid "Открыть F3"\n',
            self.po + '\nmsgid "Открыть F3"\nmsgstr "Open F3"',
        ]
        for data in cases:
            with self.subTest(data=data), self.assertRaises(ValueError):
                catalog.lint(self.entries, data)


if __name__ == "__main__":
    unittest.main()
