"""Tests for the offline station data pipeline.

Run with: python -m unittest discover -s tests -v
"""

from __future__ import annotations

import hashlib
import json
import math
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import station_pipeline as sp  # noqa: E402

FIXTURE = ROOT / "data" / "fixtures" / "synthetic_stations.geojson"


def _line(group: str, name: str, line: str, coords, code: str | None = None):
    props = {
        "N02_001": "11",
        "N02_002": "2",
        "N02_003": line,
        "N02_004": "Test Op",
        "N02_005": name,
        "N02_005g": group,
    }
    if code is not None:
        props["N02_005c"] = code
    return {
        "type": "Feature",
        "properties": props,
        "geometry": {"type": "LineString", "coordinates": coords},
    }


def _station(sid: int, lat: float, lon: float, name: str = "S"):
    return {
        "id": sid,
        "name": name,
        "lat": sp.quantize(lat),
        "lon": sp.quantize(lon),
    }


class GeoMathTests(unittest.TestCase):
    def test_haversine_same_point_is_zero(self):
        self.assertEqual(sp.haversine_meters(35.68, 139.70, 35.68, 139.70), 0.0)

    def test_haversine_one_degree_at_equator(self):
        distance = sp.haversine_meters(0.0, 0.0, 0.0, 1.0)
        self.assertAlmostEqual(distance, 111194.9, delta=1.0)

    def test_haversine_tokyo_osaka(self):
        distance = sp.haversine_meters(35.681236, 139.767125, 34.702485, 135.495951)
        self.assertGreater(distance, 403000.0)
        self.assertLess(distance, 403100.0)

    def test_quantize_roundtrip(self):
        for value in (35.681236, 139.767125, -0.000004, 0.0):
            self.assertAlmostEqual(sp.dequantize(sp.quantize(value)), value, delta=1e-5)

    def test_quantize_rounds_to_nearest(self):
        self.assertEqual(sp.quantize(35.681236), 3568124)
        self.assertEqual(sp.quantize(-0.000004), 0)

    def test_line_midpoint_simple(self):
        lat, lon = sp._line_midpoint([[139.70, 35.68], [139.72, 35.68]])
        self.assertAlmostEqual(lat, 35.68, places=6)
        self.assertAlmostEqual(lon, 139.71, places=6)

    def test_line_midpoint_uses_arc_length(self):
        # Two equal-length segments; the midpoint is the shared vertex.
        lat, lon = sp._line_midpoint([[0.0, 0.0], [0.01, 0.0], [0.01, 0.01]])
        self.assertAlmostEqual(lat, 0.0, places=6)
        self.assertAlmostEqual(lon, 0.01, places=6)

    def test_line_midpoint_single_point(self):
        self.assertEqual(sp._line_midpoint([[139.7, 35.68]]), (35.68, 139.7))

    def test_representative_point_point(self):
        feature = {
            "geometry": {"type": "Point", "coordinates": [139.7, 35.68]},
        }
        self.assertEqual(sp.representative_point(feature), (35.68, 139.7))

    def test_representative_point_multiline_uses_longest_component(self):
        feature = {
            "geometry": {
                "type": "MultiLineString",
                "coordinates": [
                    [[139.70, 35.68], [139.701, 35.68]],
                    [[139.71, 35.69], [139.712, 35.69], [139.714, 35.69]],
                ],
            }
        }
        lat, lon = sp.representative_point(feature)
        self.assertAlmostEqual(lat, 35.69, places=6)
        self.assertAlmostEqual(lon, 139.712, places=6)


class MergeTests(unittest.TestCase):
    def test_fixture_merges_same_group_and_same_name_within_500m(self):
        features = sp.load_station_features(FIXTURE)
        stations = sp.merge_station_features(features)
        by_name = {}
        for station in stations:
            by_name.setdefault(station["name"], []).append(station)

        alpha = by_name["Alpha"]
        self.assertEqual(len(alpha), 2)
        merged = [s for s in alpha if s["members"] == 3][0]
        self.assertEqual(merged["id"], 1)
        self.assertEqual(merged["groups"], 2)
        self.assertEqual(merged["line"], "Line B")
        self.assertEqual(merged["lat"], sp.quantize(35.68003333333333))
        self.assertEqual(merged["lon"], sp.quantize(139.7008))

        far = [s for s in alpha if s["members"] == 1][0]
        self.assertEqual(far["id"], 3)

    def test_same_name_farther_than_500m_stays_separate(self):
        features = [
            _line("000001", "Alpha", "A", [[139.7000, 35.6800], [139.7002, 35.6800]]),
            _line("000002", "Alpha", "B", [[139.7100, 35.6800], [139.7102, 35.6800]]),
        ]
        stations = sp.merge_station_features(features)
        self.assertEqual(len(stations), 2)
        self.assertEqual({s["id"] for s in stations}, {1, 2})

    def test_same_group_different_names_stays_separate_with_unique_ids(self):
        features = [
            _line("000012", "NameOne", "M", [[139.7090, 35.6890], [139.7092, 35.6890]]),
            _line("000012", "NameTwo", "N", [[139.7091, 35.6891], [139.7093, 35.6891]]),
        ]
        stations = sp.merge_station_features(features)
        self.assertEqual(len(stations), 2)
        self.assertEqual(len({s["id"] for s in stations}), 2)
        self.assertEqual(stations[0]["id"], 12)
        expected = int(hashlib.sha1(b"000012|NameTwo").hexdigest()[:8], 16)
        self.assertEqual(stations[1]["id"], expected)

    def test_duplicate_features_are_merged(self):
        feature = _line("000001", "Alpha", "A", [[139.7000, 35.6800], [139.7002, 35.6800]])
        stations = sp.merge_station_features([feature, feature])
        self.assertEqual(len(stations), 1)
        self.assertEqual(stations[0]["members"], 2)
        self.assertEqual(stations[0]["groups"], 1)

    def test_missing_group_code_falls_back_to_station_code(self):
        feature = _line(None, "Fallback", "L", [[139.7080, 35.6880], [139.7082, 35.6880]], "000011")
        stations = sp.merge_station_features([feature])
        self.assertEqual(stations[0]["id"], 11)
        self.assertEqual(stations[0]["name"], "Fallback")

    def test_fixture_region_boundaries(self):
        features = sp.load_station_features(FIXTURE)
        merged = sp.merge_station_features(features)
        selected = sp.filter_regions(merged, ["kanto", "kansai"])
        names = {s["name"] for s in selected}
        self.assertIn("Gamma", names)
        self.assertNotIn("GammaOut", names)
        self.assertIn("Delta", names)
        self.assertNotIn("DeltaOut", names)
        self.assertEqual(len(selected), 10)

    def test_region_for_boundary_and_outside(self):
        self.assertEqual(sp.region_for(34.8, 138.4), "kanto")
        self.assertEqual(sp.region_for(35.8, 136.6), "kansai")
        self.assertEqual(sp.region_for(40.0, 140.0), "japan")
        self.assertEqual(sp.region_for(34.7999, 138.4), "japan")
        self.assertEqual(sp.region_for(35.8001, 136.6), "japan")
        self.assertIsNone(sp.region_for(0.0, 0.0))

    def test_japan_region_includes_all_fixture_stations(self):
        features = sp.load_station_features(FIXTURE)
        merged = sp.merge_station_features(features)
        selected = sp.filter_regions(merged, ["japan"])
        self.assertEqual(len(selected), 12)


class NearestTests(unittest.TestCase):
    def setUp(self):
        self.stations = [
            _station(5, 35.68, 139.70),
            _station(2, 35.68, 139.70),
            _station(9, 35.68, 139.70),
            _station(1, 35.69, 139.70),
        ]

    def test_tie_break_by_id(self):
        result = sp.nearest_bruteforce(self.stations, 35.68, 139.70, limit=10)
        self.assertEqual([r["id"] for r in result], [2, 5, 9, 1])

    def test_limit(self):
        result = sp.nearest_bruteforce(self.stations, 35.68, 139.70, limit=2)
        self.assertEqual([r["id"] for r in result], [2, 5])

    def test_limit_zero(self):
        self.assertEqual(sp.nearest_bruteforce(self.stations, 35.68, 139.70, limit=0), [])

    def test_max_distance(self):
        result = sp.nearest_bruteforce(self.stations, 35.68, 139.70, limit=10, max_distance=100.0)
        self.assertEqual([r["id"] for r in result], [2, 5, 9])

    def test_empty(self):
        self.assertEqual(sp.nearest_bruteforce([], 35.68, 139.70), [])

    def test_dense_same_location_returns_lowest_ids(self):
        stations = [_station(i, 35.68, 139.70) for i in range(100, 0, -1)]
        result = sp.nearest_bruteforce(stations, 35.68, 139.70, limit=10)
        self.assertEqual([r["id"] for r in result], list(range(1, 11)))

    def test_grid_matches_bruteforce_on_fixture(self):
        features = sp.load_station_features(FIXTURE)
        stations = sp.filter_regions(sp.merge_station_features(features), ["kanto", "kansai"])
        queries = [
            (35.68, 139.70),
            (35.69, 139.71),
            (34.8, 138.4),
            (35.8, 136.6),
            (0.0, 0.0),
        ]
        for lat, lon in queries:
            for limit in (1, 3, 10):
                for max_distance in (None, 500.0, 5000.0):
                    expected = sp.nearest_bruteforce(
                        stations, lat, lon, limit=limit, max_distance=max_distance
                    )
                    actual = sp.nearest_grid(
                        stations, lat, lon, limit=limit, max_distance=max_distance
                    )
                    self.assertEqual(
                        [(r["id"], round(r["distance"], 6)) for r in actual],
                        [(r["id"], round(r["distance"], 6)) for r in expected],
                        msg=f"lat={lat} lon={lon} limit={limit} max={max_distance}",
                    )

    def test_grid_matches_bruteforce_on_dense_grid(self):
        stations = []
        sid = 1
        for i in range(-5, 6):
            for j in range(-5, 6):
                stations.append(_station(sid, 35.68 + i * 0.005, 139.70 + j * 0.005))
                sid += 1
        for lat, lon in ((35.68, 139.70), (35.701, 139.723), (35.65, 139.65)):
            expected = sp.nearest_bruteforce(stations, lat, lon, limit=10)
            actual = sp.nearest_grid(stations, lat, lon, limit=10)
            self.assertEqual(
                [(r["id"], round(r["distance"], 6)) for r in actual],
                [(r["id"], round(r["distance"], 6)) for r in expected],
            )


class DatasetTests(unittest.TestCase):
    def test_fixture_regenerates_dataset(self):
        features = sp.load_station_features(FIXTURE)
        dataset = sp.build_dataset(
            features,
            ["kanto", "kansai"],
            {
                "source": "synthetic",
                "sourceUrl": "https://example.invalid",
                "license": "CC BY 4.0",
                "attribution": "test",
                "dataDate": "2024-12-31",
                "downloaded": "2026-12-26",
                "inputSha256": "test",
            },
        )
        self.assertEqual(dataset["meta"]["count"], 10)
        self.assertEqual(dataset["meta"]["quantizeScale"], 100000)
        self.assertIn("500 m", dataset["meta"]["transform"])
        self.assertEqual(len(dataset["stations"]), 10)
        ids = [s["id"] for s in dataset["stations"]]
        self.assertEqual(ids, sorted(ids))
        self.assertEqual(len(set(ids)), len(ids))

    def test_write_monkeyc(self):
        features = sp.load_station_features(FIXTURE)
        dataset = sp.build_dataset(features, ["kanto", "kansai"], {"source": "synthetic"})
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "StationData.mc"
            sp.write_monkeyc(dataset, path)
            text = path.read_text(encoding="utf-8")
        self.assertIn("module StationData {", text)
        self.assertIn("const COUNT = 10;", text)
        self.assertIn("const REGION_COUNT = 2;", text)
        self.assertIn('var REGION_NAMES = ["首都圏", "関西"];', text)
        self.assertIn("var REGION_IDS = [", text)
        self.assertIn("var REGION_COUNTS = [", text)
        self.assertIn("var IDS = [1, 3, 4, 5, 7, 9, 10, 11, 12, 2030693221];", text)
        self.assertIn('"NameOne"', text)
        self.assertIn('"NameTwo"', text)

    def test_write_monkeyc_field(self):
        features = sp.load_station_features(FIXTURE)
        dataset = sp.build_dataset(features, ["kanto", "kansai"], {"source": "synthetic"})
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "StationDataFieldData.mc"
            sp.write_monkeyc_field(dataset, path)
            text = path.read_text(encoding="utf-8")
        self.assertIn("module StationData {", text)
        self.assertIn("const COUNT = 10;", text)
        self.assertIn("const GRID_CELL_DEGREES = 0.05;", text)
        self.assertIn("var LATS = [", text)
        self.assertIn("var LONS = [", text)
        self.assertIn("var NAME_CHUNKS = [", text)
        self.assertIn("var NAME_OFFSETS = [", text)
        self.assertIn("var NAME_CHUNK_STARTS = [", text)
        self.assertNotIn("var NAMES = [", text)
        self.assertIn("var GRID_KEYS = [", text)
        self.assertIn("var GRID_STARTS = [", text)
        self.assertIn("var GRID_INDICES = [", text)
        self.assertNotIn("var IDS = [", text)
        self.assertNotIn("var LINES = [", text)
        self.assertNotIn("var REGION_IDS = [", text)
        self.assertNotIn("var REGION_COUNTS = [", text)

    def test_mc_escape(self):
        self.assertEqual(sp._mc_escape('a"b\\c\nd'), 'a\\"b\\\\c\\nd')

    def test_load_station_features_prefers_utf8_in_zip(self):
        features = sp.load_station_features(FIXTURE)
        payload = json.dumps({"type": "FeatureCollection", "features": features}, ensure_ascii=False)
        with tempfile.TemporaryDirectory() as tmp:
            zip_path = Path(tmp) / "N02.zip"
            with zipfile.ZipFile(zip_path, "w") as archive:
                archive.writestr("Shift_JIS/N02-24_Station.geojson", '{"features": []}')
                archive.writestr("UTF-8/N02-24_Station.geojson", payload)
            loaded = sp.load_station_features(zip_path)
        self.assertEqual(len(loaded), len(features))

    def test_sha256_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "data.bin"
            path.write_bytes(b"station-hop")
            self.assertEqual(
                sp.sha256_file(path),
                hashlib.sha256(b"station-hop").hexdigest(),
            )


if __name__ == "__main__":
    unittest.main()
