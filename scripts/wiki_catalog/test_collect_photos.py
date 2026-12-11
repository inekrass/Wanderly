import unittest

from collect_photos import merge_credit, normalize_author


class AuthorNormalizationTests(unittest.TestCase):
    def test_preserves_full_names(self):
        self.assertEqual(normalize_author("Dennis G. Jarvis"), ("Dennis G. Jarvis", ""))

    def test_preserves_account_names(self):
        self.assertEqual(normalize_author("User:Tim Tim (VD fr)"), ("Tim Tim (VD fr)", ""))

    def test_deduplicates_explicit_repetitions(self):
        for text in ["Kolforn ( Kolforn )", "Kolforn; KOLFORN", "Kolforn, Kolforn"]:
            with self.subTest(text=text):
                self.assertEqual(normalize_author(text), ("Kolforn", ""))

    def test_removes_explicit_residence_in_plain_text_or_flickr_markup(self):
        for text in [
            "Warren LeMay from USA",
            '<a href="https://www.flickr.com/people/warrenlemay/">Warren LeMay</a> from Chicago, IL, United States',
        ]:
            with self.subTest(text=text):
                self.assertEqual(normalize_author(text), ("Warren LeMay", ""))

    def test_decodes_html_without_losing_name_parts(self):
        self.assertEqual(normalize_author("<b>Jörg</b> Braukmann &amp; Kate Reading"),
                         ("Jörg Braukmann & Kate Reading", ""))

    def test_preserves_all_distinct_authors(self):
        self.assertEqual(normalize_author("<ul><li>Tiia Monto</li><li>Bernard Gagnon</li></ul>"),
                         ("Tiia Monto · Bernard Gagnon", ""))
        self.assertEqual(normalize_author(
            '<a href="https://www.flickr.com/people/one/">Tiia Monto</a> from USA<br>Bernard Gagnon'
        ), ("Tiia Monto · Bernard Gagnon", ""))

    def test_removes_explicit_contact_from_display(self):
        self.assertEqual(normalize_author("Ada Example (ada@example.org)"), ("Ada Example", ""))

    def test_keeps_author_requests_separate_from_license_boilerplate(self):
        author, request = normalize_author(
            "<b>Kolforn</b> (<a>Kolforn</a>)<br>"
            "<i>I'd appreciate if you could mail me (editor@example.org) before using this photo.</i>"
            "<div>This file is licensed under Creative Commons Attribution-Share Alike 4.0. "
            "You are free to copy, distribute and remix the work under these conditions.</div>"
        )
        self.assertEqual(author, "Kolforn")
        self.assertIn("I'd appreciate", request)
        self.assertNotIn("editor@example.org", request)
        self.assertNotIn("Creative Commons", request)
        self.assertEqual(merge_credit(author, "Own work", "© Kolforn", request),
                         f"Own work\n\n{request}")

    def test_ambiguous_metadata_requires_review(self):
        for text in ["", "No machine-readable author provided. Calips assumed.",
                     "Ada Example from an unidentified agency", "Please attribute this file.",
                     "Ada Example. I took this on holiday."]:
            with self.subTest(text=text):
                with self.assertRaisesRegex(ValueError, "editorial review"):
                    normalize_author(text)


if __name__ == "__main__":
    unittest.main()
