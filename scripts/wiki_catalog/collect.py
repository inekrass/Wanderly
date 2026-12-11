#!/usr/bin/env python3
"""Collect reviewable Wikimedia leads. Never imports data into the app."""
import argparse
import html
import json
import math
import re
import sys
import unicodedata
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode

from collect_photos import fetch_api, metadata, plain_text

DATA = "https://www.wikidata.org/w/api.php"
ROOT = Path(__file__).resolve().parents[2]
CONFIG = Path(__file__).with_name("countries.json")
REVIEW_ROOT = ROOT / "coursework-local"
QID = re.compile(r"Q[1-9][0-9]*")

# The bounded listing parser and coordinate helpers are adapted from wiki-probe/probe.py.
def plain(text):
    """Conservative preview, not a complete MediaWiki renderer; preserve raw text separately."""
    text = re.sub(r"\[\[(?:[^]|]*\|)?([^]]+)\]\]", r"\1", text or "")
    text = re.sub(r"\[https?://\S+\s+([^]]+)\]", r"\1", text)
    text = re.sub(r"<[^>]+>", "", text)
    return re.sub(r"\s+", " ", html.unescape(text).replace("'''", "").replace("''", "")).strip()


def split_fields(body):
    fields, start, braces, links = [], 0, 0, 0
    i = 0
    while i < len(body):
        pair = body[i:i + 2]
        if pair in {"{{", "}}", "[[", "]]"}:
            braces += int(pair == "{{") - int(pair == "}}")
            links += int(pair == "[[") - int(pair == "]]")
            i += 2
            continue
        if body[i] == "|" and braces == 0 and links == 0:
            fields.append(body[start:i])
            start = i + 1
        i += 1
    fields.append(body[start:])
    return fields


def listings(text):
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    for match in re.finditer(r"\{\{\s*(see|do|listing|eat|sleep|buy|drink|go)\s*\|", text, re.I):
        depth, i = 1, match.end()
        while i < len(text) and depth:
            pair = text[i:i + 2]
            if pair in {"{{", "}}"}:
                depth += 1 if pair == "{{" else -1
                i += 2
            else:
                i += 1
        if depth:
            continue
        fields = {}
        for part in split_fields(text[match.end():i - 2]):
            if "=" in part:
                key, value = part.split("=", 1)
                fields[key.strip().lower()] = value.strip()
        fields["listing_type"] = match.group(1).lower()
        yield fields


def values(entity, prop):
    claims = entity.get("claims", {}).get(prop, [])
    preferred = [c for c in claims if c.get("rank") == "preferred"]
    return [c["mainsnak"]["datavalue"]["value"] for c in (preferred or claims)
            if c.get("rank") != "deprecated" and "datavalue" in c["mainsnak"]]


def coordinate(latitude, longitude):
    try:
        lat, lon = float(latitude), float(longitude)
        if math.isfinite(lat) and math.isfinite(lon) and -90 <= lat <= 90 and -180 <= lon <= 180:
            return {"latitude": lat, "longitude": lon}
    except (ValueError, TypeError):
        pass
    return None


def distance(a, b):
    p1, p2 = math.radians(a["latitude"]), math.radians(b["latitude"])
    dlat = p2 - p1
    dlon = math.radians(b["longitude"] - a["longitude"])
    h = math.sin(dlat / 2)**2 + math.cos(p1) * math.cos(p2) * math.sin(dlon / 2)**2
    return round(6371000 * 2 * math.asin(min(1, math.sqrt(h))))


def normalized(name):
    return unicodedata.normalize("NFKC", plain(name)).casefold()


def file_title(value):
    value = plain(value).replace("_", " ")
    return "File:" + re.sub(r"^(?:file|image):", "", value, flags=re.I) if value else None


class Wikimedia:
    def __init__(self, cache):
        self.cache = cache
        self.remaining = 25
        self.errors = []
        self.stopped = False

    def request(self, label, operation):
        if self.stopped or self.remaining <= 0:
            self.errors.append({"step": label, "error": "Requests suspended after throttling or budget limit"})
            return {}
        self.remaining -= 1
        try:
            return operation()
        except (OSError, ValueError, KeyError) as error:
            self.errors.append({"step": label, "error": str(error)})
            self.stopped = (isinstance(error, HTTPError) and error.code in {429, 503}
                            or "maxlag" in str(error).lower())
            return {}

    def api(self, endpoint, **params):
        def load():
            query = urlencode(dict(**params, format="json", formatversion=2, maxlag=5))
            return fetch_api(f"{endpoint}?{query}", self.cache)
        return self.request(params["action"], load)


def discover(client, config):
    site = f'https://{config["wikivoyageLanguage"]}.wikivoyage.org'
    response = client.api(site + "/w/api.php", action="query", prop="revisions",
                          rvprop="content|ids", rvslots="main",
                          titles="|".join(config["pages"]), redirects=1)
    records, duplicates = [], 0
    qids, names = set(), set()
    for page in response.get("query", {}).get("pages", []):
        revisions = page.get("revisions") or [{}]
        revision = revisions[0]
        content = revision.get("slots", {}).get("main", {}).get("content")
        if not isinstance(content, str) or "revid" not in revision:
            client.errors.append({"step": page["title"], "error": "Missing Wikivoyage revision"})
            continue
        for entry in listings(content):
            if entry["listing_type"] not in {"see", "do", "listing"} or not plain(entry.get("name")):
                continue
            qid = entry.get("wikidata", "")
            qid = qid if QID.fullmatch(qid) else None
            key = (page["title"], normalized(entry["name"]))
            if key in names or (qid and qid in qids):
                duplicates += 1
                continue
            names.add(key)
            if qid:
                qids.add(qid)
            records.append(dict(page=page["title"], name=plain(entry["name"]), wikidataId=qid,
                                context=plain(entry.get("content")) or None,
                                coordinate=coordinate(entry.get("lat"), entry.get("long") or entry.get("lon")),
                                image=file_title(entry.get("image")),
                                source=f"{site}/w/index.php?oldid={revision['revid']}"))
    return records, duplicates


def describe_photo(page):
    if not page or not page.get("imageinfo"):
        return None
    info = page["imageinfo"][0]
    ext = info.get("extmetadata", {})
    def get(key):
        return plain_text(ext.get(key, {}).get("value", "")) or None
    return dict(title=page["title"], author=get("Artist"), license=get("LicenseShortName"),
                licenseURL=get("LicenseUrl"), originalURL=info.get("descriptionurl"),
                credit=get("Credit"), restrictions=get("Restrictions"))


def enrich(client, records, selection, config):
    qids = sorted({row["wikidataId"] for row in selection if row.get("wikidataId")})
    entities = {}
    for start in range(0, len(qids), 25):
        result = client.api(DATA, action="wbgetentities", ids="|".join(qids[start:start + 25]),
                            props="labels|descriptions|claims", languages="|".join(config["labelLanguages"]))
        entities.update(result.get("entities", {}))
    candidates, photo_selection = [], {}
    for item in selection:
        qid = item.get("wikidataId")
        matches = [r for r in records if (qid and r["wikidataId"] == qid) or (
            item.get("listing") and item.get("page") == r["page"]
            and normalized(item["listing"]) == normalized(r["name"]))]
        entity = entities.get(qid, {})
        p625 = [p for p in values(entity, "P625") if p.get("globe", "").endswith("/Q2")
                and coordinate(p.get("latitude"), p.get("longitude"))]
        point = coordinate(p625[0]["latitude"], p625[0]["longitude"]) if p625 else None
        distances = [distance(point, r["coordinate"]) for r in matches if point and r["coordinate"]]
        titles = list(dict.fromkeys(t for t in (
            [file_title(t) for t in item.get("photos", []) + values(entity, "P18")]
            + [r["image"] for r in matches]) if t))[:3]
        if titles:
            photo_selection[item["id"]] = titles
        flags = []
        if not matches:
            flags.append("no_matching_wikivoyage_listing")
        if not point:
            flags.append("no_wikidata_coordinates")
        if len(p625) > 1:
            flags.append("multiple_wikidata_coordinates")
        if any(d > 1000 for d in distances):
            flags.append("coordinates_disagree_over_1km")
        if not titles:
            flags.append("no_photo_candidate")
        if not entity.get("claims"):
            flags.append("wikidata_claims_missing")
        page_source = next((r["source"] for r in records if r["page"] == item.get("page")), None)
        candidates.append(dict(id=item["id"], wikidataId=qid, wikivoyage=matches,
                               wikivoyagePageContext=page_source,
                               wikidata=dict(labels=entity.get("labels", {}),
                                             descriptions=entity.get("descriptions", {}),
                                             coordinates=p625, locatedIn=values(entity, "P131"),
                                             country=values(entity, "P17"), types=values(entity, "P31"),
                                             source=f"https://www.wikidata.org/wiki/{qid}" if qid else None),
                               coordinateDifferencesMetres=distances, photoTitles=titles, flags=flags))
    titles = list(dict.fromkeys(t for group in photo_selection.values() for t in group))
    pages = {}
    for start in range(0, len(titles), 24):
        batch = titles[start:start + 24]
        pages.update(client.request("Commons imageinfo", lambda: metadata(batch, client.cache)))
    for item in candidates:
        item["photoCandidates"] = [describe_photo(pages.get(title)) or {"title": title, "metadataMissing": True}
                                   for title in item["photoTitles"]]
    return candidates, photo_selection


def main():
    configs = json.loads(CONFIG.read_text(encoding="utf-8"))
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("country", type=str.upper, choices=configs)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--selection", type=Path, help="Reviewed IDs with optional Wikidata QIDs and Commons titles")
    args = parser.parse_args()
    output = args.output.resolve()
    if not output.is_relative_to(REVIEW_ROOT.resolve()) or output == REVIEW_ROOT.resolve():
        parser.error("Choose a dedicated output directory under coursework-local/")
    try:
        selection = json.loads(args.selection.read_text(encoding="utf-8")) if args.selection else []
    except (OSError, ValueError) as error:
        parser.error(f"Could not read selection: {error}")
    if not isinstance(selection, list) or len(selection) > 40:
        parser.error("Selection must be a JSON array with at most 40 objects")
    ids, qids = set(), set()
    for row in selection:
        if not isinstance(row, dict):
            parser.error("Each selection entry must be an object")
        aid, qid = row.get("id"), row.get("wikidataId")
        if (not isinstance(aid, str) or not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", aid)
                or aid in ids or qid is not None and
                (not isinstance(qid, str) or not QID.fullmatch(qid) or qid in qids)):
            parser.error("Selection IDs and supplied QIDs must be valid and unique")
        photos = row.get("photos", [])
        if (not isinstance(photos, list) or
                any(not isinstance(title, str) or "|" in title for title in photos) or
                any(key in row and not isinstance(row[key], str) for key in ("page", "listing"))):
            parser.error("Use strings for page and listing, and an array of file titles for photos")
        ids.add(aid)
        if qid:
            qids.add(qid)
    cache = output / "cache"
    cache.mkdir(parents=True, exist_ok=True)
    client = Wikimedia(cache)
    records, duplicates = discover(client, configs[args.country])
    candidates, photos = enrich(client, records, selection, configs[args.country])
    result = dict(countryCode=args.country, status="editorial_review_required", listings=records,
                  duplicatesRemoved=duplicates, candidates=candidates, errors=client.errors)
    for name, data in (("collection.json", result), ("photo-selection.json", photos)):
        (output / name).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{args.country}: {len(records)} listings, {duplicates} duplicates removed, "
          f"{len(candidates)} selected, {len(photos)} photo groups, {len(client.errors)} source issues")
    for error in client.errors:
        print(f"{error['step']}: {error['error']}", file=sys.stderr)
    return 1 if client.errors else 0


if __name__ == "__main__":
    sys.exit(main())
