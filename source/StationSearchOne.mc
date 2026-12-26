import Toybox.Lang;
import Toybox.Math;

// Minimal nearest-station search for the Data Field build.
// The Data Field has a 256 KiB memory limit and a very small stack, so the
// query and search state live in module variables instead of stack frames.
module StationSearchOne {
    var queryLat = 0.0;
    var queryLon = 0.0;
    var queryMaxDistance as Float? = null;
    var queryMinDistance as Float? = null;

    var bestIndex = -1;
    var bestDistance = 0.0;
    var i = 0;
    var key = 0;
    var start = 0;
    var end = 0;
    var k = 0;
    var idx = 0;
    var sLat = 0.0;
    var sLon = 0.0;
    var distance = 0.0;
    var cellDeg = 0.0;
    var searchRadius = 0.0;
    var cosLat = 0.0;
    var cellMeters = 0.0;
    var cellLat = 0;
    var cellLon = 0;
    var cellLatDeg = 0.0;
    var cellLonDeg = 0.0;
    var cellDist = 0.0;
    var lonDist = 0.0;
    var count = 0;

    function nearestOne() as Dictionary? {
        cellDeg = StationData.GRID_CELL_DEGREES;
        searchRadius = queryMaxDistance;
        if (searchRadius == null) {
            searchRadius = 50000.0;
        }
        cosLat = Math.cos(queryLat * Math.PI / 180.0);
        if (cosLat < 0.0) {
            cosLat = 0.0;
        }
        cellMeters = cellDeg * 111000.0 * cosLat;
        bestIndex = -1;
        bestDistance = 0.0;
        count = StationData.GRID_KEYS.size();
        i = 0;
        while (i < count) {
            key = StationData.GRID_KEYS[i] as Number;
            cellLat = Math.floor(key / 100000).toNumber();
            cellLon = key % 100000;
            cellLatDeg = (cellLat + 0.5) * cellDeg;
            cellLonDeg = (cellLon + 0.5) * cellDeg;
            if (cellLatDeg < queryLat) {
                cellDist = queryLat - cellLatDeg;
            } else {
                cellDist = cellLatDeg - queryLat;
            }
            if (cellLonDeg < queryLon) {
                lonDist = queryLon - cellLonDeg;
            } else {
                lonDist = cellLonDeg - queryLon;
            }
            lonDist = lonDist * cosLat;
            if (lonDist > cellDist) {
                cellDist = lonDist;
            }
            if (cellDist * 111000.0 <= searchRadius + cellMeters) {
                start = StationData.GRID_STARTS[i] as Number;
                end = StationData.GRID_STARTS[i + 1] as Number;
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
            i++;
        }
        if (bestIndex < 0) {
            return null;
        }
        return {
            :index => bestIndex,
            :name => StationData.NAMES[bestIndex],
            :lat => StationData.LATS[bestIndex],
            :lon => StationData.LONS[bestIndex]
        };
    }
}
