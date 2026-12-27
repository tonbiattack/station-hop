import Toybox.Lang;
import Toybox.Math;

// Minimal nearest-station search for the Data Field build.
// The Data Field has a 256 KiB memory limit and a very small heap, so the
// query and search state live in module variables instead of stack frames.
// Only the 3x3 grid cells around the current position are inspected.
module StationSearchOne {
    var queryLat = 0.0;
    var queryLon = 0.0;
    var queryMaxDistance as Float? = null;
    var queryMinDistance as Float? = null;

    var bestIndex = -1;
    var bestDistance = 0.0;
    var cellDeg = 0.0;
    var latCell = 0;
    var lonCell = 0;
    var dx = 0;
    var dy = 0;
    var key = 0;
    var pos = 0;
    var start = 0;
    var end = 0;
    var k = 0;
    var idx = 0;
    var sLat = 0.0;
    var sLon = 0.0;
    var distance = 0.0;
    var lo = 0;
    var hi = 0;
    var mid = 0;
    var midKey = 0;

    function nameAt(index as Number) as String {
        var start = StationData.NAME_OFFSETS[index] as Number;
        var end = (StationData.NAME_OFFSETS[index + 1] as Number) - 1;
        var chunk = 0;
        while (chunk + 1 < StationData.NAME_CHUNK_STARTS.size() &&
               start >= (StationData.NAME_CHUNK_STARTS[chunk + 1] as Number)) {
            chunk++;
        }
        var base = StationData.NAME_CHUNK_STARTS[chunk] as Number;
        return StationData.NAME_CHUNKS[chunk].substring(start - base, end - base);
    }

    function nearestOne() as Dictionary? {
        cellDeg = StationData.GRID_CELL_DEGREES;
        latCell = Math.floor(queryLat / cellDeg).toNumber();
        lonCell = Math.floor(queryLon / cellDeg).toNumber();
        bestIndex = -1;
        bestDistance = 0.0;
        dx = -1;
        while (dx <= 1) {
            dy = -1;
            while (dy <= 1) {
                key = (latCell + dx) * 100000 + (lonCell + dy);
                lo = 0;
                hi = StationData.GRID_KEYS.size() - 1;
                pos = -1;
                while (lo <= hi) {
                    mid = (lo + hi) >> 1;
                    midKey = StationData.GRID_KEYS[mid] as Number;
                    if (midKey == key) {
                        pos = mid;
                        break;
                    }
                    if (midKey < key) {
                        lo = mid + 1;
                    } else {
                        hi = mid - 1;
                    }
                }
                if (pos >= 0) {
                    start = StationData.GRID_STARTS[pos] as Number;
                    end = StationData.GRID_STARTS[pos + 1] as Number;
                    k = start;
                    while (k < end) {
                        idx = StationData.GRID_INDICES[k] as Number;
                        sLat = (StationData.LATS[idx] as Number) / 100000.0;
                        sLon = (StationData.LONS[idx] as Number) / 100000.0;
                        distance = Geo.distanceMeters(queryLat, queryLon, sLat, sLon);
                        if ((queryMaxDistance == null || distance <= queryMaxDistance) &&
                            (queryMinDistance == null || distance >= queryMinDistance)) {
                            if (bestIndex < 0 || distance < bestDistance) {
                                bestIndex = idx;
                                bestDistance = distance;
                            }
                        }
                        k++;
                    }
                }
                dy++;
            }
            dx++;
        }
        if (bestIndex < 0) {
            return null;
        }
        return {
            :index => bestIndex,
            :name => nameAt(bestIndex),
            :lat => StationData.LATS[bestIndex],
            :lon => StationData.LONS[bestIndex]
        };
    }
}
