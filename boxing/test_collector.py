import tempfile
import unittest
from pathlib import Path
from defusedxml.common import DTDForbidden
from collector import parse, refresh, validate, deduplicate, category


class CollectorTests(unittest.TestCase):
    def test_atom(self):
        data = b'<feed xmlns="http://www.w3.org/2005/Atom"><entry><title>Test</title><published>2025-01-15T12:00:00Z</published><link href="https://boxxer.com/test?utm_id=2"/></entry></feed>'
        row, = parse("BOXXER", data)
        self.assertEqual(row["url"], "https://boxxer.com/test")
        self.assertEqual(len(list(deduplicate([row, row]))), 1)

    def test_rss(self):
        data = b'<rss><channel><item><title>Test</title><link>https://www.boxxer.com/a</link><pubDate>Sat, 03 Jan 2026 10:00:00 GMT</pubDate></item></channel></rss>'
        self.assertEqual(len(list(parse("BOXXER", data))), 1)

    def test_safety(self):
        for url in ("http://boxxer.com", "https://boxxer.com.example", "https://boxxer.com@evil.example"):
            with self.assertRaises(ValueError):
                validate("BOXXER", url)
        with self.assertRaises(DTDForbidden):
            list(parse("BOXXER", b'<!DOCTYPE rss><rss/>'))

    def test_rumours_take_priority(self):
        self.assertEqual(category("Reportedly postponed"), "Boxing Rumours")

    def test_outage_preserves_previous_snapshot(self):
        with tempfile.TemporaryDirectory() as d:
            out = Path(d) / "feed.json"
            out.write_text('{"items":[]}')
            def offline(source, url):
                raise TimeoutError
            self.assertFalse(refresh({"BOXXER": "https://boxxer.com"}, out, offline))
            self.assertEqual(out.read_text(), '{"items":[]}')
