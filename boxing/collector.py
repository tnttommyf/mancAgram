"""Static RSS/Atom collector. No Telegram API, client data or inbound requests."""
import hashlib
import json
import logging
import os
import re
import time
import unicodedata
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

from defusedxml.ElementTree import fromstring

SOURCES = {
    "The Ring Magazine": ("ringmagazine.com", "ringtv.com"),
    "Misfits Boxing": ("misfitsboxing.com",),
    "DAZN Boxing": ("dazn.com",),
    "Matchroom Boxing": ("matchroomboxing.com",),
    "Sky Sports Boxing": ("skysports.com",),
    "Queensberry Promotions": ("queensberry.co.uk",),
    "Boxing News": ("boxingnewsonline.net",),
    "iFL TV": ("ifltv.com",),
    "talkSPORT Boxing": ("talksport.com",),
    "BOXXER": ("boxxer.com",),
}
CATEGORIES = ("Boxing News", "Fight Announcements", "Upcoming Fights",
              "Fight Results", "Boxing Rumours")
PATTERNS = [
    (4, r"\b(rumou?rs?|reportedly|allegedly|in talks|speculation|could face|unconfirmed)\b"),
    (3, r"\b(results?|defeats?|defeated|knocked out|beats|wins|stops|victory|draws?)\b"),
    (1, r"\b(announc(?:ed|es|ement)|official|confirmed|postponed|cancelled|canceled|rescheduled)\b"),
    (2, r"\b(upcoming|preview|fight week|how to watch|start time|undercard|ringwalks?)\b"),
]


def category(title):
    for index, pattern in PATTERNS:
        if re.search(pattern, title, re.I):
            return CATEGORIES[index]
    return CATEGORIES[0]


def validate(source, url):
    parts = urlsplit(url)
    host = parts.hostname or ""
    if (parts.scheme != "https" or parts.username is not None or parts.port not in (443, None)
            or not any(host == d or host == "www." + d for d in SOURCES[source])):
        raise ValueError("Unapproved URL")
    return parts


def canonical(source, url):
    parts = validate(source, url)
    query = [(k, v) for k, v in parse_qsl(parts.query, keep_blank_values=True)
             if not k.lower().startswith("utm_") and k.lower() not in ("fbclid", "gclid")]
    return urlunsplit(("https", parts.hostname, parts.path, urlencode(query), ""))


def published(raw):
    try:
        dt = datetime.fromisoformat(raw)
    except ValueError:
        dt = parsedate_to_datetime(raw)
    if dt is None or dt.tzinfo is None:
        raise ValueError("No publication timezone")
    return int(dt.timestamp())


def parse(source, data):
    if len(data) > 2_000_000:
        raise ValueError("Feed too large")
    root = fromstring(data, forbid_dtd=True)
    for node in root.iter():
        node.tag = node.tag.split("}")[-1]
    if root.tag not in ("rss", "feed", "RDF"):
        raise ValueError("Not a syndication feed")
    for item in root.iter():
        if item.tag not in ("item", "entry"):
            continue
        title = " ".join((item.findtext("title") or "").split())
        link = next((x.get("href") or x.text for x in item.findall("link")
                     if x.get("rel", "alternate") == "alternate"), None)
        raw_date = item.findtext("pubDate") or item.findtext("published") or item.findtext("updated")
        if not title or not link or not raw_date or len(title) > 500:
            continue
        try:
            url = canonical(source, link.strip())
            stamp = published(raw_date.strip())
        except (ValueError, TypeError, OverflowError):
            continue
        yield dict(id=hashlib.sha256(url.encode()).hexdigest(), source=source,
                   url=url, publishedAt=stamp, title=title, category=category(title))


def deduplicate(rows):
    urls, titles = set(), set()
    for row in sorted(rows, key=lambda x: -x["publishedAt"]):
        title = re.sub(r"\W+", "", unicodedata.normalize("NFKC", row["title"]).casefold())
        if row["url"] in urls or title in titles:
            continue
        urls.add(row["url"])
        titles.add(title)
        yield row


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def fetch(source, url):
    validate(source, url)
    req = Request(url, headers={"User-Agent": "mancAgram-Boxing/0.1",
                                "Accept": "application/rss+xml, application/atom+xml, application/xml"})
    with build_opener(NoRedirect).open(req, timeout=12) as res:
        return list(parse(source, res.read(2_000_001)))


def refresh(feeds, target, load=fetch):
    if not feeds or not isinstance(feeds, dict) or set(feeds) - SOURCES.keys():
        raise ValueError("Configure only authorized sources")
    previous = json.loads(target.read_text())["items"] if target.exists() else []
    rows, failed = [], []
    for source, url in feeds.items():
        try:
            rows.extend(load(source, url))
        except Exception:
            logging.warning("No fresh data from %s", source)
            failed.append(source)
    if len(failed) == len(feeds):
        return False
    rows.extend(row for row in previous if row["source"] in feeds)
    result = dict(updatedAt=int(datetime.now(timezone.utc).timestamp()), staleSources=failed,
                  items=list(deduplicate(rows))[:500])
    target.parent.mkdir(parents=True, exist_ok=True)
    tmp = target.with_suffix(".tmp")
    tmp.write_text(json.dumps(result, ensure_ascii=False), encoding="utf-8")
    tmp.replace(target)
    return True


if __name__ == "__main__":
    feeds = json.loads(os.environ["BOXING_AUTHORIZED_FEEDS"])
    destination = Path(os.environ.get("BOXING_OUTPUT", "public/boxing.json"))
    while True:
        refresh(feeds, destination)
        time.sleep(900)
