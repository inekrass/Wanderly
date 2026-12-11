import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError, URLError

import collect
import collect_photos


class CollectorTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.client = collect.Wikimedia(Path(directory.name))
        self.config = {
            "wikivoyageLanguage": "en",
            "pages": ["Example"],
            "labelLanguages": ["en", "ru"],
        }

    def test_listings_deduplicate_and_keep_revision(self):
        text = """
        <!-- {{see|name=Hidden}} -->
        {{see|name=First|wikidata=Q11|content=A [[place|view]] {{nested|field}}}}
        {{do|name=Alias|wikidata=Q11}}
        {{see|name=Second|lat=invalid|long=44}}
        {{see|name=second}}
        {{sleep|name=Hotel}}
        """
        revision = {"revid": 12, "slots": {"main": {"content": text}}}
        with patch.object(self.client, "api", return_value={"query": {"pages": [
            {"title": "Example", "revisions": [revision]},
            {"title": "Unavailable", "revisions": [{"revid": 13}]},
        ]}}):
            records, duplicates = collect.discover(self.client, self.config)
        self.assertEqual([r["name"] for r in records], ["First", "Second"])
        self.assertEqual(duplicates, 2)
        self.assertEqual(records[0]["source"], "https://en.wikivoyage.org/w/index.php?oldid=12")
        self.assertIn("A view", records[0]["context"])
        self.assertIsNone(records[1]["coordinate"])
        self.assertEqual(self.client.errors[0]["step"], "Unavailable")
        for lat, lon in [("nan", 44), (91, 42), (42, "inf"), (None, 42)]:
            self.assertIsNone(collect.coordinate(lat, lon))

    def test_enrich_missing_entities_and_missing_commons_metadata(self):
        selection = [{"id": "ge-test", "wikidataId": "Q11", "photos": ["File:Example.jpg"]}]
        with patch.object(self.client, "api", return_value={"entities": {"Q11": {"missing": ""}}}):
            with patch.object(collect, "metadata", return_value={}):
                enriched, photos = collect.enrich(self.client, [], selection, self.config)
        self.assertEqual(photos, {"ge-test": ["File:Example.jpg"]})
        self.assertIn("wikidata_claims_missing", enriched[0]["flags"])
        self.assertIn("no_wikidata_coordinates", enriched[0]["flags"])
        self.assertEqual(enriched[0]["photoCandidates"], [
            {"title": "File:Example.jpg", "metadataMissing": True},
        ])

    def test_network_failure_keeps_partial_run_available(self):
        with patch.object(collect, "fetch_api", side_effect=URLError("offline")):
            self.assertEqual(self.client.api(collect.DATA, action="query"), {})
        self.assertIn("offline", self.client.errors[0]["error"])
        self.assertFalse(self.client.stopped)

    def test_throttling_stops_later_requests(self):
        error = HTTPError(collect.DATA, 429, "Too Many Requests", {}, None)
        with patch.object(collect, "fetch_api", side_effect=error) as api:
            self.client.api(collect.DATA, action="query")
            self.client.api(collect.DATA, action="wbgetentities")
        self.assertTrue(self.client.stopped)
        self.assertEqual(api.call_count, 1)

    def test_maxlag_is_not_cached(self):
        with patch.object(collect_photos, "urlopen") as urlopen, patch.object(collect_photos.time, "sleep"):
            urlopen.return_value.__enter__.return_value.read.return_value = b'{"error":{"code":"maxlag"}}'
            self.client.api(collect.DATA, action="query")
        self.assertTrue(self.client.stopped)
        self.assertEqual(list(self.client.cache.iterdir()), [])

    def test_api_cache_used_without_network(self):
        url = collect.DATA + "?action=query"
        cached = self.client.cache / hashlib.sha256(url.encode()).hexdigest()
        cached.write_text(json.dumps({"query": {"pages": []}}), encoding="utf-8")
        with patch.object(collect_photos, "urlopen", side_effect=AssertionError("Unexpected network call")):
            self.assertEqual(collect_photos.fetch_api(url, self.client.cache), {"query": {"pages": []}})


if __name__ == "__main__":
    unittest.main()
