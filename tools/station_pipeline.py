"""Station data pipeline for station-hop.

Reads MLIT N02 station GeoJSON (or a fixture), merges station features by
group code, computes a representative point, quantizes coordinates, and
writes a processed JSON plus a Monkey C data module.

Only the Python standard library is used so the pipeline is reproducible on
any machine with Python 3.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import zipfile
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple

EARTH_RADIUS_M = 6371000.0
QUANTIZE_SCALE = 100000  # 1e-5 degrees, about 1.1 m
# Spatial grid cell size used by the on-device nearest search. 0.02 degrees is
# roughly 2.2 km north-south and 1.8 km east-west at Tokyo's latitude.
GRID_CELL_DEGREES = 0.02
# MLIT's own group code uses 300 m. We additionally merge same-name groups
# within 500 m so that, for example, JR and subway platforms of "東京" become
# one destination. Same-name stations farther apart stay separate.
SAME_NAME_MERGE_METERS = 500.0

# Coarse regional filters. They intentionally include some neighbouring
# prefectures; the region field is a hint, not an administrative boundary.
REGIONS: Dict[str, Tuple[float, float, float, float]] = {
    # (lat_min, lat_max, lon_min, lon_max)
    "kanto": (34.8, 37.2, 138.4, 141.0),
    "kansai": (33.4, 35.8, 134.2, 136.6),
    # Coarse Japan bounding box used for feasibility measurements.
    "japan": (20.0, 46.0, 122.0, 154.0),
}

# Regions shown in the on-device collection screen. The order is stable and
# is also used for the generated REGION_IDS array.
REGION_ORDER = ("kanto", "kansai")
REGION_LABELS = {"kanto": "首都圏", "kansai": "関西"}


def haversine_meters(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Great-circle distance in metres."""
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.asin(min(1.0, math.sqrt(a)))


def quantize(value: float) -> int:
    return int(round(value * QUANTIZE_SCALE))


def dequantize(value: int) -> float:
    return value / QUANTIZE_SCALE


def _line_midpoint(coords: Sequence[Sequence[float]]) -> Tuple[float, float]:
    """Arc-length midpoint of a lon/lat polyline."""
    if not coords:
        raise ValueError("empty line")
    if len(coords) == 1:
        return float(coords[0][1]), float(coords[0][0])

    lengths: List[float] = []
    total = 0.0
    for i in range(1, len(coords)):
        lon1, lat1 = coords[i - 1][0], coords[i - 1][1]
        lon2, lat2 = coords[i][0], coords[i][1]
        seg = haversine_meters(lat1, lon1, lat2, lon2)
        lengths.append(seg)
        total += seg
    if total == 0.0:
        return float(coords[0][1]), float(coords[0][0])

    half = total / 2.0
    acc = 0.0
    for i, seg in enumerate(lengths):
        if acc + seg >= half:
            t = (half - acc) / seg if seg > 0 else 0.0
            lon1, lat1 = coords[i][0], coords[i][1]
            lon2, lat2 = coords[i + 1][0], coords[i + 1][1]
            return lat1 + (lat2 - lat1) * t, lon1 + (lon2 - lon1) * t
        acc += seg
    return float(coords[-1][1]), float(coords[-1][0])


def representative_point(feature: Dict[str, Any]) -> Tuple[float, float]:
    """Return (lat, lon) representative point for a station feature."""
    geom = feature.get("geometry") or {}
    gtype = geom.get("type")
    coords = geom.get("coordinates")
    if gtype == "Point":
        return float(coords[1]), float(coords[0])
    if gtype == "LineString":
        return _line_midpoint(coords)
    if gtype == "MultiLineString":
        # Use the longest component's midpoint.
        best: Optional[Tuple[float, float]] = None
        best_len = -1.0
        for line in coords:
            if not line:
                continue
            length = 0.0
            for i in range(1, len(line)):
                length += haversine_meters(line[i - 1][1], line[i - 1][0], line[i][1], line[i][0])
            if length > best_len:
                best_len = length
                best = _line_midpoint(line)
        if best is None:
            raise ValueError("empty MultiLineString")
        return best
    raise ValueError(f"unsupported geometry type: {gtype}")


def _feature_props(feature: Dict[str, Any]) -> Dict[str, str]:
    props = feature.get("properties") or {}
    return {str(k): ("" if v is None else str(v)) for k, v in props.items()}


def _station_key(props: Dict[str, str], lat: float, lon: float) -> Tuple[str, str]:
    """Stable grouping key.

    N02_005g is MLIT's group code (same name within 300 m). If it is missing,
    fall back to the station code, then to a deterministic name/coordinate key.
    The name is part of the key so a malformed group code can never merge
    different station names.
    """
    name = props.get("N02_005", "").strip()
    group = props.get("N02_005g", "").strip()
    code = props.get("N02_005c", "").strip()
    if group:
        return group, name
    if code:
        return code, name
    digest = hashlib.sha1(f"{name}|{lat:.5f}|{lon:.5f}".encode("utf-8")).hexdigest()[:12]
    return digest, name


def merge_station_features(features: Iterable[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """Merge N02 station features into one record per station destination.

    First pass: MLIT group code + name (same name within 300 m).
    Second pass: same-name groups within SAME_NAME_MERGE_METERS (500 m).
    """
    groups: Dict[Tuple[str, str], List[Dict[str, Any]]] = {}
    for feature in features:
        props = _feature_props(feature)
        lat, lon = representative_point(feature)
        key = _station_key(props, lat, lon)
        groups.setdefault(key, []).append(
            {
                "props": props,
                "lat": lat,
                "lon": lon,
            }
        )

    # First pass: one record per MLIT group.
    group_records: List[Dict[str, Any]] = []
    for (group_code, name), members in groups.items():
        c_lat = sum(m["lat"] for m in members) / len(members)
        c_lon = sum(m["lon"] for m in members) / len(members)
        chosen = min(
            members,
            key=lambda m: haversine_meters(c_lat, c_lon, m["lat"], m["lon"]),
        )
        props = chosen["props"]
        group_records.append(
            {
                "id": _station_id(group_code, props, chosen["lat"], chosen["lon"]),
                "group": group_code,
                "name": name or props.get("N02_005", "").strip(),
                "line": props.get("N02_003", "").strip(),
                "operator": props.get("N02_004", "").strip(),
                "lat": chosen["lat"],
                "lon": chosen["lon"],
                "members": members,
            }
        )

    # Second pass: cluster same-name groups within the merge distance.
    by_name: Dict[str, List[Dict[str, Any]]] = {}
    for record in group_records:
        by_name.setdefault(record["name"], []).append(record)

    stations: List[Dict[str, Any]] = []
    for name, records in by_name.items():
        records.sort(key=lambda r: r["id"])
        clusters: List[List[Dict[str, Any]]] = []
        for record in records:
            placed = False
            for cluster in clusters:
                c_lat = sum(r["lat"] for r in cluster) / len(cluster)
                c_lon = sum(r["lon"] for r in cluster) / len(cluster)
                if haversine_meters(c_lat, c_lon, record["lat"], record["lon"]) <= SAME_NAME_MERGE_METERS:
                    cluster.append(record)
                    placed = True
                    break
            if not placed:
                clusters.append([record])

        for cluster in clusters:
            all_members = [m for r in cluster for m in r["members"]]
            c_lat = sum(m["lat"] for m in all_members) / len(all_members)
            c_lon = sum(m["lon"] for m in all_members) / len(all_members)
            chosen = min(
                cluster,
                key=lambda r: (haversine_meters(c_lat, c_lon, r["lat"], r["lon"]), r["id"]),
            )
            stations.append(
                {
                    "id": chosen["id"],
                    "group": chosen["group"],
                    "name": name,
                    "line": chosen["line"],
                    "operator": chosen["operator"],
                    "lat": quantize(c_lat),
                    "lon": quantize(c_lon),
                    "members": len(all_members),
                    "groups": len(cluster),
                }
            )
    _resolve_duplicate_ids(stations)
    return stations


def _resolve_duplicate_ids(stations: List[Dict[str, Any]]) -> None:
    """Sort stations and make IDs unique.

    A malformed N02_005g can be shared by different station names. The name is
    part of the merge key, so those stations stay separate, but the group code
    alone would give them the same ID. Keep the first (sorted by ID, name) and
    derive a deterministic fallback ID for the rest.
    """
    stations.sort(key=lambda s: (s["id"], s["name"]))
    seen = set()
    for station in stations:
        sid = station["id"]
        if sid in seen:
            digest = hashlib.sha1(f"{station['group']}|{station['name']}".encode("utf-8")).hexdigest()
            new_id = int(digest[:8], 16)
            while new_id in seen:
                digest = hashlib.sha1(digest.encode("utf-8")).hexdigest()
                new_id = int(digest[:8], 16)
            station["id"] = new_id
            sid = new_id
        seen.add(sid)


def _station_id(group_code: str, props: Dict[str, str], lat: float, lon: float) -> int:
    """Integer stable ID derived from the MLIT group/station code."""
    for raw in (group_code, props.get("N02_005g", ""), props.get("N02_005c", "")):
        raw = raw.strip()
        if raw.isdigit():
            return int(raw)
    digest = hashlib.sha1(f"{props.get('N02_005','')}|{lat:.5f}|{lon:.5f}".encode("utf-8")).hexdigest()
    return int(digest[:8], 16)


def region_for(lat: float, lon: float) -> Optional[str]:
    for name, (lat_min, lat_max, lon_min, lon_max) in REGIONS.items():
        if lat_min <= lat <= lat_max and lon_min <= lon <= lon_max:
            return name
    return None


def filter_regions(stations: Iterable[Dict[str, Any]], regions: Sequence[str]) -> List[Dict[str, Any]]:
    include_all = "japan" in regions
    selected: List[Dict[str, Any]] = []
    for station in stations:
        lat = dequantize(station["lat"])
        lon = dequantize(station["lon"])
        region = region_for(lat, lon)
        if region is not None and (include_all or region in regions):
            item = dict(station)
            item["region"] = region
            selected.append(item)
    return selected


def nearest_bruteforce(
    stations: Sequence[Dict[str, Any]],
    lat: float,
    lon: float,
    limit: int = 10,
    max_distance: Optional[float] = None,
) -> List[Dict[str, Any]]:
    """Reference nearest-station search with deterministic tie-break by ID."""
    candidates: List[Dict[str, Any]] = []
    for station in stations:
        s_lat = dequantize(station["lat"])
        s_lon = dequantize(station["lon"])
        distance = haversine_meters(lat, lon, s_lat, s_lon)
        if max_distance is not None and distance > max_distance:
            continue
        candidates.append(
            {
                "id": station["id"],
                "name": station["name"],
                "lat": station["lat"],
                "lon": station["lon"],
                "distance": distance,
            }
        )
    candidates.sort(key=lambda c: (round(c["distance"], 9), c["id"]))
    return candidates[:limit]


def nearest_grid(
    stations: Sequence[Dict[str, Any]],
    lat: float,
    lon: float,
    limit: int = 10,
    max_distance: Optional[float] = None,
    cell_degrees: float = 0.01,
) -> List[Dict[str, Any]]:
    """Grid-indexed nearest search used to cross-check the brute-force result."""
    grid: Dict[Tuple[int, int], List[int]] = {}
    for index, station in enumerate(stations):
        s_lat = dequantize(station["lat"])
        s_lon = dequantize(station["lon"])
        cell = (math.floor(s_lat / cell_degrees), math.floor(s_lon / cell_degrees))
        grid.setdefault(cell, []).append(index)

    if max_distance is None:
        # Expand rings until the nearest candidate is closer than the next ring.
        max_ring = 1000
    else:
        # 1 degree latitude is about 111 km; use a generous cell radius.
        max_ring = int(math.ceil(max_distance / (cell_degrees * 111000.0))) + 1

    center = (math.floor(lat / cell_degrees), math.floor(lon / cell_degrees))
    if not grid:
        return []
    min_lat_cell = min(cell[0] for cell in grid)
    max_lat_cell = max(cell[0] for cell in grid)
    min_lon_cell = min(cell[1] for cell in grid)
    max_lon_cell = max(cell[1] for cell in grid)
    if (
        center[0] < min_lat_cell - 1
        or center[0] > max_lat_cell + 1
        or center[1] < min_lon_cell - 1
        or center[1] > max_lon_cell + 1
    ):
        # Far outside the indexed area: ring expansion would scan mostly empty
        # cells, so the reference scan is both cheaper and exact.
        return nearest_bruteforce(stations, lat, lon, limit=limit, max_distance=max_distance)
    if max_distance is None:
        max_ring = max(
            max(abs(cell[0] - center[0]), abs(cell[1] - center[1])) for cell in grid
        )
    else:
        max_ring = min(
            max_ring,
            max(max(abs(cell[0] - center[0]), abs(cell[1] - center[1])) for cell in grid),
        )
    # The smallest cell width is in longitude at this latitude. A station in
    # ring r+1 is at least r cell widths away, so this is a safe lower bound.
    cell_meters = cell_degrees * 111000.0 * max(0.0, math.cos(math.radians(lat)))
    candidates: List[Dict[str, Any]] = []
    for ring in range(max_ring + 1):
        for dx in range(-ring, ring + 1):
            for dy in range(-ring, ring + 1):
                if max(abs(dx), abs(dy)) != ring:
                    continue
                for index in grid.get((center[0] + dx, center[1] + dy), []):
                    station = stations[index]
                    s_lat = dequantize(station["lat"])
                    s_lon = dequantize(station["lon"])
                    distance = haversine_meters(lat, lon, s_lat, s_lon)
                    if max_distance is not None and distance > max_distance:
                        continue
                    candidates.append(
                        {
                            "id": station["id"],
                            "name": station["name"],
                            "lat": station["lat"],
                            "lon": station["lon"],
                            "distance": distance,
                        }
                    )
        candidates.sort(key=lambda c: (round(c["distance"], 9), c["id"]))
        if len(candidates) >= limit:
            worst = candidates[limit - 1]["distance"]
            if ring * cell_meters > worst:
                break
    return candidates[:limit]


def load_station_features(path: Path) -> List[Dict[str, Any]]:
    """Load station features from GeoJSON or an N02 zip archive."""
    if path.suffix.lower() == ".zip":
        with zipfile.ZipFile(path) as archive:
            names = [n for n in archive.namelist() if n.endswith("_Station.geojson")]
            if not names:
                raise ValueError(f"no *_Station.geojson in {path}")
            # Prefer UTF-8 if both exist.
            names.sort(key=lambda n: (0 if "UTF-8" in n else 1, n))
            with archive.open(names[0]) as handle:
                data = json.load(handle)
    else:
        with path.open(encoding="utf-8") as handle:
            data = json.load(handle)
    return data.get("features", [])


def build_dataset(
    features: Iterable[Dict[str, Any]],
    regions: Sequence[str],
    meta: Dict[str, Any],
) -> Dict[str, Any]:
    merged = merge_station_features(features)
    selected = filter_regions(merged, regions)
    selected.sort(key=lambda s: (s["id"], s["name"]))
    return {
        "meta": {
            **meta,
            "regions": list(regions),
            "count": len(selected),
            "quantizeScale": QUANTIZE_SCALE,
            "transform": (
                "representative point = arc-length midpoint of the N02 station "
                "LineString; features merged by N02_005g + name; same-name groups "
                f"within {SAME_NAME_MERGE_METERS:.0f} m merged; station point = "
                "centroid of all member features; coordinates quantized to 1e-5 deg"
            ),
        },
        "stations": selected,
    }


def _mc_escape(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def _name_table(
    stations: Sequence[Dict[str, Any]],
) -> Tuple[List[str], List[int], List[int]]:
    """Build a compact name table: newline-terminated chunks plus offsets.

    The Data Field has a very small heap, so storing thousands of separate
    String objects is too expensive. A few chunk strings and an offset array
    keep the same names with far fewer objects. Chunks stay below the Monkey C
    string size limit (32767 bytes).
    """
    names = [s["name"] for s in stations]
    chunks: List[str] = []
    offsets: List[int] = []
    chunk_starts: List[int] = []
    current: List[str] = []
    current_bytes = 0
    global_pos = 0
    for name in names:
        entry = name + "\n"
        entry_bytes = len(entry.encode("utf-8"))
        if current and current_bytes + entry_bytes > 30000:
            chunks.append("".join(current))
            current = []
            current_bytes = 0
        if not current:
            chunk_starts.append(global_pos)
        offsets.append(global_pos)
        current.append(entry)
        current_bytes += entry_bytes
        global_pos += len(entry)
    if current:
        chunks.append("".join(current))
    offsets.append(global_pos)
    return chunks, offsets, chunk_starts


def build_grid(
    stations: Sequence[Dict[str, Any]],
    cell_degrees: float = GRID_CELL_DEGREES,
) -> Dict[str, Any]:
    """Build a flat spatial grid for the on-device nearest search.

    Cell key = lat_cell * 100000 + lon_cell. The generated Monkey C module
    stores sorted keys, the start offset of each cell's indices, and the
    concatenated station indices.
    """
    cells: Dict[int, List[int]] = {}
    lat_cells: List[int] = []
    lon_cells: List[int] = []
    for index, station in enumerate(stations):
        s_lat = dequantize(station["lat"])
        s_lon = dequantize(station["lon"])
        lat_cell = math.floor(s_lat / cell_degrees)
        lon_cell = math.floor(s_lon / cell_degrees)
        lat_cells.append(lat_cell)
        lon_cells.append(lon_cell)
        key = lat_cell * 100000 + lon_cell
        cells.setdefault(key, []).append(index)

    keys = sorted(cells)
    starts: List[int] = []
    indices: List[int] = []
    for key in keys:
        starts.append(len(indices))
        indices.extend(cells[key])
    starts.append(len(indices))
    return {
        "cellDegrees": cell_degrees,
        "keys": keys,
        "starts": starts,
        "indices": indices,
        "minLatCell": min(lat_cells) if lat_cells else 0,
        "maxLatCell": max(lat_cells) if lat_cells else 0,
        "minLonCell": min(lon_cells) if lon_cells else 0,
        "maxLonCell": max(lon_cells) if lon_cells else 0,
    }


def write_monkeyc(dataset: Dict[str, Any], path: Path) -> None:
    stations = dataset["stations"]
    ids = ", ".join(str(s["id"]) for s in stations)
    lats = ", ".join(str(s["lat"]) for s in stations)
    lons = ", ".join(str(s["lon"]) for s in stations)
    names = ", ".join(f'"{_mc_escape(s["name"])}"' for s in stations)
    name_chunks, name_offsets, name_chunk_starts = _name_table(stations)
    name_chunks_text = ", ".join(f'"{_mc_escape(c)}"' for c in name_chunks)
    name_offsets_text = ", ".join(str(o) for o in name_offsets)
    name_chunk_starts_text = ", ".join(str(o) for o in name_chunk_starts)
    lines = ", ".join(f'"{_mc_escape(s["line"])}"' for s in stations)
    grid = build_grid(stations)
    grid_keys = ", ".join(str(k) for k in grid["keys"])
    grid_starts = ", ".join(str(s) for s in grid["starts"])
    grid_indices = ", ".join(str(i) for i in grid["indices"])
    region_ids = ", ".join(
        str(REGION_ORDER.index(s["region"]) if s.get("region") in REGION_ORDER else -1)
        for s in stations
    )
    region_names = ", ".join(f'"{REGION_LABELS[r]}"' for r in REGION_ORDER)
    region_counts = ", ".join(
        str(sum(1 for s in stations if s.get("region") == r)) for r in REGION_ORDER
    )
    meta = dataset["meta"]
    version = ":".join(
        [
            str(meta.get("source", "")),
            str(meta.get("dataDate", "")),
            ",".join(meta.get("regions", [])),
            str(len(stations)),
            str(meta.get("inputSha256", ""))[:8],
        ]
    )
    content = f"""// Generated by tools/station_pipeline.py. Do not edit by hand.
// Source: {meta.get("source", "")}
// License: {meta.get("license", "")}
module StationData {{
    const DATA_VERSION = "{_mc_escape(version)}";
    const COUNT = {len(stations)};
    const GRID_CELL_DEGREES = {grid["cellDegrees"]};
    const GRID_MIN_LAT_CELL = {grid["minLatCell"]};
    const GRID_MAX_LAT_CELL = {grid["maxLatCell"]};
    const GRID_MIN_LON_CELL = {grid["minLonCell"]};
    const GRID_MAX_LON_CELL = {grid["maxLonCell"]};
    const REGION_COUNT = {len(REGION_ORDER)};
    // Large array literals are declared as var: the 9.3.0 const type checker
    // overflows its stack on multi-thousand-element const arrays.
    var IDS = [{ids}];
    var LATS = [{lats}];
    var LONS = [{lons}];
    var NAMES = [{names}];
    var NAME_CHUNKS = [{name_chunks_text}];
    var NAME_OFFSETS = [{name_offsets_text}];
    var NAME_CHUNK_STARTS = [{name_chunk_starts_text}];
    var LINES = [{lines}];
    var REGION_IDS = [{region_ids}];
    var REGION_NAMES = [{region_names}];
    var REGION_COUNTS = [{region_counts}];
    var GRID_KEYS = [{grid_keys}];
    var GRID_STARTS = [{grid_starts}];
    var GRID_INDICES = [{grid_indices}];
}}
"""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def write_monkeyc_field(
    dataset: Dict[str, Any],
    path: Path,
    cell_degrees: float = 0.05,
) -> None:
    """Write the smaller data module used by the memory-limited Data Field.

    The Data Field only needs station names, coordinates and the grid index.
    IDs, line names and region metadata are omitted to stay inside the
    Forerunner 165 Music Data Field memory limit. The Data Field uses a
    coarser grid than the Device App so the on-device scan allocates fewer
    boxed numbers while it searches.
    """
    stations = dataset["stations"]
    lats = ", ".join(str(s["lat"]) for s in stations)
    lons = ", ".join(str(s["lon"]) for s in stations)
    name_chunks, name_offsets, name_chunk_starts = _name_table(stations)
    name_chunks_text = ", ".join(f'"{_mc_escape(c)}"' for c in name_chunks)
    name_offsets_text = ", ".join(str(o) for o in name_offsets)
    name_chunk_starts_text = ", ".join(str(o) for o in name_chunk_starts)
    grid = build_grid(stations, cell_degrees)
    grid_keys = ", ".join(str(k) for k in grid["keys"])
    grid_starts = ", ".join(str(s) for s in grid["starts"])
    grid_indices = ", ".join(str(i) for i in grid["indices"])
    meta = dataset["meta"]
    version = ":".join(
        [
            str(meta.get("source", "")),
            str(meta.get("dataDate", "")),
            ",".join(meta.get("regions", [])),
            str(len(stations)),
            str(meta.get("inputSha256", ""))[:8],
        ]
    )
    content = f"""// Generated by tools/station_pipeline.py. Do not edit by hand.
// Data Field subset: names, coordinates and grid index only.
// Source: {meta.get("source", "")}
// License: {meta.get("license", "")}
module StationData {{
    const DATA_VERSION = "{_mc_escape(version)}";
    const COUNT = {len(stations)};
    const GRID_CELL_DEGREES = {grid["cellDegrees"]};
    const GRID_MIN_LAT_CELL = {grid["minLatCell"]};
    const GRID_MAX_LAT_CELL = {grid["maxLatCell"]};
    const GRID_MIN_LON_CELL = {grid["minLonCell"]};
    const GRID_MAX_LON_CELL = {grid["maxLonCell"]};
    // Large array literals are declared as var: the 9.3.0 const type checker
    // overflows its stack on multi-thousand-element const arrays.
    var LATS = [{lats}];
    var LONS = [{lons}];
    var NAME_CHUNKS = [{name_chunks_text}];
    var NAME_OFFSETS = [{name_offsets_text}];
    var NAME_CHUNK_STARTS = [{name_chunk_starts_text}];
    var GRID_KEYS = [{grid_keys}];
    var GRID_STARTS = [{grid_starts}];
    var GRID_INDICES = [{grid_indices}];
}}
"""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="N02 zip or Station GeoJSON")
    parser.add_argument("--output", required=True, type=Path, help="processed JSON")
    parser.add_argument("--mc-output", type=Path, help="Monkey C data module")
    parser.add_argument("--mc-field-output", type=Path, help="Monkey C data module for the Data Field")
    parser.add_argument("--regions", default="kanto,kansai", help="comma-separated regions")
    parser.add_argument("--source", default="国土数値情報 鉄道データ N02-24")
    parser.add_argument("--source-url", default="https://nlftp.mlit.go.jp/ksj/gml/datalist/KsjTmplt-N02-2024.html")
    parser.add_argument("--license", default="CC BY 4.0")
    parser.add_argument("--data-date", default="2024-12-31")
    parser.add_argument("--downloaded", default="")
    args = parser.parse_args(argv)

    regions = [r.strip() for r in args.regions.split(",") if r.strip()]
    features = load_station_features(args.input)
    meta = {
        "source": args.source,
        "sourceUrl": args.source_url,
        "license": args.license,
        "attribution": "国土交通省「国土数値情報（鉄道データ）」",
        "dataDate": args.data_date,
        "downloaded": args.downloaded,
        "inputSha256": sha256_file(args.input),
    }
    dataset = build_dataset(features, regions, meta)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(dataset, ensure_ascii=False, indent=1), encoding="utf-8")
    if args.mc_output:
        write_monkeyc(dataset, args.mc_output)
    if args.mc_field_output:
        write_monkeyc_field(dataset, args.mc_field_output)
    print(f"wrote {len(dataset['stations'])} stations to {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
