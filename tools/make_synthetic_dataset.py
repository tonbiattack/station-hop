"""Generate deterministic synthetic station datasets for memory measurements.

The output is a processed dataset JSON (same shape as data/stations.json) and
optionally a Monkey C data module. It is intended for feasibility tests only;
the committed app data comes from tools/station_pipeline.py.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Optional, Sequence

import station_pipeline as sp


def make_dataset(count: int, center_lat: float = 35.68, center_lon: float = 139.70) -> dict:
    side = int(math.ceil(math.sqrt(count)))
    stations = []
    for i in range(count):
        row = i // side
        col = i % side
        lat = center_lat + (row - side / 2.0) * 0.001
        lon = center_lon + (col - side / 2.0) * 0.001
        stations.append(
            {
                "id": i + 1,
                "group": f"{i + 1:06d}",
                "name": f"Synthetic {i + 1}",
                "line": f"Line {i % 10}",
                "operator": "Synthetic",
                "lat": sp.quantize(lat),
                "lon": sp.quantize(lon),
                "members": 1,
                "groups": 1,
                "region": "kanto",
            }
        )
    return {
        "meta": {
            "source": "synthetic",
            "sourceUrl": "https://example.invalid/synthetic",
            "license": "CC BY 4.0",
            "attribution": "synthetic test data",
            "dataDate": "2026-12-26",
            "downloaded": "2026-12-26",
            "inputSha256": "synthetic",
            "regions": ["kanto"],
            "count": len(stations),
            "quantizeScale": sp.QUANTIZE_SCALE,
            "transform": "synthetic grid; not real station data",
        },
        "stations": stations,
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--count", required=True, type=int)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--mc-output", type=Path)
    args = parser.parse_args(argv)

    dataset = make_dataset(args.count)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(dataset, ensure_ascii=False, indent=1), encoding="utf-8")
    if args.mc_output:
        sp.write_monkeyc(dataset, args.mc_output)
    print(f"wrote {len(dataset['stations'])} synthetic stations to {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
