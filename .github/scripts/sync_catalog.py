#!/usr/bin/env python3
"""Refresh the TMDB metadata cache without changing playable catalog entries."""

import json
import os
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "remote/catalog.json"
BUNDLED_COPY = ROOT / "assets/data/catalog.json"
CATEGORIES = {
    "now_playing": ("/movie/now_playing", "movie", {"region": "TR"}),
    "upcoming": ("/movie/upcoming", "movie", {"region": "TR"}),
    "popular_tv": ("/tv/popular", "tv", {}),
    "turkish_tv": ("/discover/tv", "tv", {
        "with_origin_country": "TR", "sort_by": "popularity.desc",
    }),
    "trending_movies": ("/trending/movie/week", "movie", {}),
    "turkish_movies": ("/discover/movie", "movie", {
        "with_origin_country": "TR", "sort_by": "popularity.desc",
    }),
    "international_movies": ("/movie/popular", "movie", {}),
    "international_tv": ("/tv/top_rated", "tv", {}),
}
PAGES = 2


def request(path, api_key, language="tr-TR", **params):
    query = urllib.parse.urlencode({
        "api_key": api_key, "language": language, **params,
    })
    url = "https://api.themoviedb.org/3" + path + "?" + query
    try:
        with urllib.request.urlopen(url, timeout=30) as response:
            data = json.load(response)
    except (OSError, ValueError):
        # urllib exceptions can contain the URL and therefore the API key.
        raise RuntimeError("TMDB request failed; cache was not updated.") from None
    if not isinstance(data, dict):
        raise RuntimeError("Invalid TMDB response; cache was not updated.")
    return data


def trailer(results):
    if not isinstance(results, list):
        raise RuntimeError("Invalid TMDB videos response.")
    for video in results:
        if not isinstance(video, dict):
            continue
        key = video.get("key")
        if (video.get("site") == "YouTube" and video.get("type") == "Trailer"
                and video.get("official") is True
                and isinstance(key, str) and re.fullmatch(r"[A-Za-z0-9_-]{11}", key)):
            return key
    return None


def build_cache(catalog, api_key):
    old_cache = catalog.get("tmdb", {})
    old_details = old_cache.get("details", {}) if isinstance(old_cache, dict) else {}
    categories, search = {}, {}
    details = dict(old_details) if isinstance(old_details, dict) else {}
    refreshed = set()
    for category, (path, media_type, params) in CATEGORIES.items():
        pages = []
        for page in range(1, PAGES + 1):
            data = request(path, api_key, page=page, **params)
            results = data.get("results")
            total = data.get("total_pages")
            if not isinstance(results, list) or not isinstance(total, int) or total < 1:
                raise RuntimeError("Invalid TMDB category response.")
            if data.get("page") != page:
                raise RuntimeError("Unexpected TMDB category page.")
            clean = []
            for item in results:
                if not isinstance(item, dict):
                    continue
                title = item.get("name" if media_type == "tv" else "title")
                item_id = item.get("id")
                if not isinstance(item_id, int) or not isinstance(title, str) or not title.strip():
                    continue
                clean.append(item)
                key = f"{media_type}-{item_id}"
                if key not in refreshed:
                    detail = request(f"/{media_type}/{item_id}", api_key)
                    if not detail.get("overview"):
                        english = request(f"/{media_type}/{item_id}", api_key, language="en-US")
                        detail["overview"] = english.get("overview", "")
                    videos = request(f"/{media_type}/{item_id}/videos", api_key)
                    video_key = trailer(videos.get("results"))
                    if video_key is None:
                        videos = request(f"/{media_type}/{item_id}/videos", api_key, language="en-US")
                        video_key = trailer(videos.get("results"))
                    detail["youtube_trailer"] = video_key
                    details[key] = detail
                    refreshed.add(key)
            if not clean:
                raise RuntimeError("Empty TMDB category response.")
            pages.append({"page": page, "total_pages": min(total, PAGES), "results": clean})
            if page >= total:
                break
        categories[category] = pages

    for item in catalog["items"]:
        title = item["title"]
        for query in {title.strip(), title.split(" (")[0].strip()}:
            if not query:
                continue
            data = request("/search/movie", api_key, query=query, include_adult="false")
            results = data.get("results")
            if not isinstance(results, list):
                raise RuntimeError("Invalid TMDB search response.")
            search[query.lower()] = next((
                result for result in results
                if isinstance(result, dict)
                and isinstance(result.get("id"), int)
                and isinstance(result.get("title"), str)
                and result["title"].strip()
                and isinstance(result.get("poster_path"), str)
                and result["poster_path"]
            ), None)
    return {"categories": categories, "details": details, "search": search}


def main():
    api_key = os.environ.get("TMDB_API_KEY", "").strip()
    if not api_key:
        raise RuntimeError("TMDB_API_KEY is not configured.")
    with CATALOG.open(encoding="utf-8") as file:
        catalog = json.load(file)
    if not isinstance(catalog.get("items"), list) or not catalog["items"]:
        raise RuntimeError("Existing playable catalog is invalid.")
    catalog["tmdb"] = build_cache(catalog, api_key)
    output = json.dumps(catalog, ensure_ascii=False, indent=2) + "\n"
    if api_key in output:
        raise RuntimeError("API key detected in catalog; cache was not updated.")
    BUNDLED_COPY.parent.mkdir(parents=True, exist_ok=True)
    CATALOG.write_text(output, encoding="utf-8")
    BUNDLED_COPY.write_text(output, encoding="utf-8")


if __name__ == "__main__":
    try:
        main()
    except Exception:
        print("Catalog sync failed; existing cache was not updated.", file=sys.stderr)
        sys.exit(1)
