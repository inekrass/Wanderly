#!/usr/bin/env python3
"""Prepare Commons photos for editorial review on macOS. Never writes app files.

Input JSON maps attraction IDs to lists of Commons file titles. Example:
  python3 scripts/wiki_catalog/collect_photos.py selection.json coursework-local/photo-review
Review proposed.json and the JPEGs before importing any resource.
"""
import argparse
import hashlib
import json
import re
import subprocess
import time
from html.parser import HTMLParser
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, urlopen

API = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "WanderlyPhotoReview/1.0 (ITMO educational project; small editorial batch)"
LICENSE = re.compile(r"https?://creativecommons\.org/licenses/(by|by-sa)/(2\.0|2\.5|3\.0|4\.0)/?")
MAX_BYTES = 300_000


class PlainText(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []

    def handle_data(self, data):
        self.parts.append(data)


def plain_text(markup):
    parser = PlainText()
    parser.feed(markup)
    return " ".join(" ".join(parser.parts).split())


def fetch(url, cache, limit, *, decode=None):
    file = cache / hashlib.sha256(url.encode()).hexdigest()
    if file.is_file():
        data = file.read_bytes()
        if decode is None:
            return data
        try:
            return decode(data)
        except ValueError:
            file.unlink(missing_ok=True)
            raise
    time.sleep(2)
    with urlopen(Request(url, headers={"User-Agent": USER_AGENT}), timeout=35) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError("Response exceeded size limit")
    result = decode(data) if decode else data
    file.write_bytes(data)
    return result


def fetch_api(url, cache):
    def decode(data):
        response = json.loads(data)
        if not isinstance(response, dict):
            raise ValueError("Unexpected Wikimedia API response")
        if "error" in response:
            raise ValueError(response["error"])
        return response

    return fetch(url, cache, 3_000_000, decode=decode)


def metadata(titles, cache):
    query = urlencode(dict(action="query", titles="|".join(titles), prop="imageinfo",
                           iiprop="url|size|mime|sha1|extmetadata", iilimit=1, iiurlwidth=960,
                           redirects=1, format="json", formatversion=2, maxlag=5))
    response = fetch_api(f"{API}?{query}", cache)
    result = {page["title"]: page for page in response["query"]["pages"]}
    for alias in reversed(response["query"].get("normalized", []) +
                          response["query"].get("redirects", [])):
        result[alias["from"]] = result[alias["to"]]
    return result


def optimize(raw, output, dimensions):
    original_long_side = max(dimensions)
    attempts = [(1200, 84), (1200, 77), (1200, 70), (1080, 77), (960, 77),
                (900, 72), (840, 72), (800, 68)]
    for edge, quality in attempts:
        subprocess.run(["sips", "-Z", str(min(edge, original_long_side)),
                        "-s", "format", "jpeg", "-s", "formatOptions", str(quality),
                        str(raw), "--out", str(output)], check=True, capture_output=True)
        if output.stat().st_size <= MAX_BYTES:
            info = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight",
                                            str(output)], text=True)
            width, height = [int(n) for n in re.findall(r"pixel(?:Width|Height): (\d+)", info)]
            if max(width, height) > 1200:
                raise ValueError("Processed image exceeds the dimension limit")
            return width, height, quality
    raise ValueError("Could not meet the JPEG budget")


def prepare(page, cache, output, seen):
    if not page.get("imageinfo"):
        raise ValueError("No Commons image metadata")
    info = page["imageinfo"][0]
    ext = info["extmetadata"]

    def field(key):
        return ext.get(key, {}).get("value", "").strip()

    license_url = field("LicenseUrl")
    match = LICENSE.fullmatch(license_url)
    author = plain_text(field("Artist"))
    license_name = f"CC {match[1].upper()} {match[2]}" if match else None
    if not match or field("LicenseShortName") != license_name or not author or field("Restrictions"):
        raise ValueError("Unverified license, author or reuse restrictions")
    original = info["descriptionurl"]
    download_url = info.get("thumburl") or info["url"]
    url = urlsplit(download_url)
    if url.scheme != "https" or url.hostname not in {"upload.wikimedia.org", "thumb.wikimedia.org"} or (
        urlsplit(original).scheme, urlsplit(original).hostname
    ) != ("https", "commons.wikimedia.org"):
        raise ValueError("Unexpected Commons source URLs")
    if info["mime"] not in {"image/jpeg", "image/png"} or info["size"] > 24_000_000:
        raise ValueError("Unsupported format or original too large")
    if info["sha1"] in seen:
        raise ValueError("Duplicate original checksum")
    data = fetch(download_url, cache, 4_000_000)
    if not info.get("thumburl") and hashlib.sha1(data).hexdigest() != info["sha1"]:
        raise ValueError("Downloaded image does not match the Commons checksum")
    # Keep an extension for sips format detection.
    raw = cache / (hashlib.sha256(data).hexdigest() + (".png" if data.startswith(b"\x89PNG") else ".jpg"))
    raw.write_bytes(data)
    name = "commons-" + hashlib.sha256(page["title"].encode()).hexdigest()[:16]
    jpeg = output / (name + ".jpg")
    draft = output / (name + ".tmp.jpg")
    try:
        width, height, quality = optimize(raw, draft, (info.get("thumbwidth", info["width"]),
                                                       info.get("thumbheight", info["height"])))
        digest = hashlib.sha256(draft.read_bytes()).hexdigest()
        if digest in seen:
            raise ValueError("Duplicate processed image")
        draft.replace(jpeg)
    finally:
        draft.unlink(missing_ok=True)
    seen.update((info["sha1"], digest))
    credit = plain_text(field("Credit"))
    return dict(source={"local": {"name": name}}, author=author, title=page["title"][5:],
                license=license_name, licenseURL="https://" + license_url.split("://", 1)[1],
                originalURL=original, credit=credit or None,
                modifications=f'{info["width"]}×{info["height"]} → {width}×{height}; перекодировано в JPEG.',
                review=dict(originalFormat=info["mime"], originalSHA1=info["sha1"], downloadURL=download_url,
                            outputSHA256=digest, width=width, height=height,
                            quality=quality, bytes=jpeg.stat().st_size))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("selection", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    selection = json.loads(args.selection.read_text(encoding="utf-8"))
    titles = list(dict.fromkeys(title for group in selection.values() for title in group))
    if not 1 <= len(titles) <= 24 or any(not title.startswith("File:") or "|" in title for title in titles):
        parser.error("Supply 1–24 explicit Commons File: titles")
    cache, output = args.output / "cache", args.output / "candidates"
    for directory in cache, output:
        directory.mkdir(parents=True, exist_ok=True)
    result = {"photos": {}, "skipped": []}
    pages = metadata(titles, cache)
    seen = set()
    throttled = False
    for attraction_id, group in selection.items():
        result["photos"][attraction_id] = []
        for title in group:
            try:
                if throttled:
                    raise ValueError("Deferred after HTTP 429; retry later")
                try:
                    photo = prepare(pages[title], cache, output, seen)
                except HTTPError as error:
                    throttled = error.code == 429
                    if throttled:
                        raise ValueError(f"HTTP 429; Retry-After={error.headers.get('Retry-After', 'unspecified')}") from error
                    raise
            except (KeyError, IndexError, ValueError, OSError, subprocess.CalledProcessError) as error:
                result["skipped"].append({"title": title, "reason": str(error)})
                print(f"Skipped {title}: {error}", flush=True)
            else:
                result["photos"][attraction_id].append(photo)
                print(f"Prepared {title}: {photo['review']['bytes']} bytes", flush=True)
    (args.output / "proposed.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main()
