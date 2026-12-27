import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch


spec = importlib.util.spec_from_file_location(
    "sync_catalog", Path(__file__).resolve().parents[1] / ".github/scripts/sync_catalog.py"
)
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


class SyncCatalogTest(unittest.TestCase):
    def test_builds_bounded_pages_and_retains_saved_details(self):
        requests = []

        def fake_request(path, api_key, language="tr-TR", **params):
            requests.append((path, language, params))
            if path == "/movie/test":
                return {"page": params["page"], "total_pages": 10, "results": [
                    {"id": 42, "title": "Film"}
                ]}
            if path == "/movie/42":
                return {"title": "Film", "overview": "" if language == "tr-TR" else "English"}
            if path == "/movie/42/videos":
                return {"results": [] if language == "tr-TR" else [
                    {"site": "YouTube", "type": "Trailer", "key": "video_42000",
                     "official": True}
                ]}
            if path == "/search/movie":
                return {"results": [{"id": 99, "title": "Classic", "poster_path": "/x.jpg"}]}
            self.fail(f"Unexpected path {path}")

        catalog = {
            "items": [{"title": "Classic (Title)"}],
            "tmdb": {"details": {"movie-1": {"title": "Saved"}}},
        }
        with patch.object(sync, "CATEGORIES", {"test": ("/movie/test", "movie", {})}), \
                patch.object(sync, "request", side_effect=fake_request):
            cache = sync.build_cache(catalog, "secret")
        self.assertEqual(len(cache["categories"]["test"]), 2)
        self.assertEqual(cache["categories"]["test"][0]["total_pages"], 2)
        self.assertEqual(cache["details"]["movie-1"]["title"], "Saved")
        self.assertEqual(cache["details"]["movie-42"]["overview"], "English")
        self.assertEqual(cache["details"]["movie-42"]["youtube_trailer"], "video_42000")
        self.assertEqual(cache["search"]["classic"]["id"], 99)
        self.assertEqual(sum(path == "/movie/42" and lang == "tr-TR"
                             for path, lang, _ in requests), 1)

    def test_rejects_invalid_or_empty_pages(self):
        with patch.object(sync, "CATEGORIES", {"test": ("/movie/test", "movie", {})}), \
                patch.object(sync, "request", return_value={"page": 1, "total_pages": 1, "results": []}):
            with self.assertRaises(RuntimeError):
                sync.build_cache({"items": []}, "secret")

    def test_trailer_only_accepts_youtube_trailer_keys(self):
        self.assertEqual(sync.trailer([
            {"site": "YouTube", "type": "Teaser", "key": "teaser", "official": True},
            {"site": "YouTube", "type": "Trailer", "key": "../bad", "official": True},
            {"site": "YouTube", "type": "Trailer", "key": "unoffici_al", "official": False},
            {"site": "YouTube", "type": "Trailer", "key": "valid-12345", "official": True},
        ]), "valid-12345")


if __name__ == "__main__":
    unittest.main()
