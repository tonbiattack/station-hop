import Toybox.Lang;
import Toybox.Math;

module StationSearch {
    const DEFAULT_LIMIT = 10;
    const DISTANCE_EPSILON = 0.0001;

    var _impl = null;

    function _getImpl() as StationSearchImpl {
        if (_impl == null) {
            _impl = new StationSearchImpl();
        }
        return _impl as StationSearchImpl;
    }

    // Nearest stations from the generated StationData arrays.
    function nearest(
        lat as Float,
        lon as Float,
        limit as Number,
        maxDistance as Float?,
        minDistance as Float?
    ) as Array {
        return _getImpl().nearest(lat, lon, limit, maxDistance, minDistance);
    }

    // Nearest single station from the generated StationData arrays.
    // Used by the Data Field, whose memory limit is much smaller than the
    // Device App's. Avoids building a candidate list for every station.
    function nearestOne(
        lat as Float,
        lon as Float,
        maxDistance as Float?,
        minDistance as Float?
    ) as Dictionary? {
        if (_impl == null) {
            _impl = new StationSearchImpl();
        }
        return (_impl as StationSearchImpl).nearestOne(lat, lon, maxDistance, minDistance);
    }

    // Same search with explicit arrays, used by unit tests and fixtures.
    function nearestFromArrays(
        ids as Array,
        lats as Array,
        lons as Array,
        names as Array,
        lines as Array,
        lat as Float,
        lon as Float,
        limit as Number,
        maxDistance as Float?,
        minDistance as Float?
    ) as Array {
        return _getImpl().nearestFromArrays(
            ids,
            lats,
            lons,
            names,
            lines,
            lat,
            lon,
            limit,
            maxDistance,
            minDistance
        );
    }
}

class StationSearchImpl {
    function nearest(
        lat as Float,
        lon as Float,
        limit as Number,
        maxDistance as Float?,
        minDistance as Float?
    ) as Array {
        return nearestGrid(lat, lon, limit, maxDistance, minDistance);
    }

    function nearestGrid(
        lat as Float,
        lon as Float,
        limit as Number,
        maxDistance as Float?,
        minDistance as Float?
    ) as Array {
        var results = [];
        if (limit <= 0) {
            return results;
        }
        var cellDeg = StationData.GRID_CELL_DEGREES;
        var latCell = Math.floor(lat / cellDeg).toNumber();
        var lonCell = Math.floor(lon / cellDeg).toNumber();
        var minLat = StationData.GRID_MIN_LAT_CELL;
        var maxLat = StationData.GRID_MAX_LAT_CELL;
        var minLon = StationData.GRID_MIN_LON_CELL;
        var maxLon = StationData.GRID_MAX_LON_CELL;
        var nearestLat = latCell;
        if (nearestLat < minLat) {
            nearestLat = minLat;
        }
        if (nearestLat > maxLat) {
            nearestLat = maxLat;
        }
        var nearestLon = lonCell;
        if (nearestLon < minLon) {
            nearestLon = minLon;
        }
        if (nearestLon > maxLon) {
            nearestLon = maxLon;
        }
        var dLat = latCell - nearestLat;
        if (dLat < 0) {
            dLat = -dLat;
        }
        var dLon = lonCell - nearestLon;
        if (dLon < 0) {
            dLon = -dLon;
        }
        var cellDistance = dLat;
        if (dLon > cellDistance) {
            cellDistance = dLon;
        }
        var cosLat = Math.cos(lat * Math.PI / 180.0);
        if (cosLat < 0.0) {
            cosLat = 0.0;
        }
        var cellMeters = cellDeg * 111000.0 * cosLat;
        var searchRadius = maxDistance;
        if (searchRadius == null) {
            searchRadius = 50000.0;
        }
        if (cellDistance * cellMeters > searchRadius) {
            return results;
        }
        var maxRing = Math.ceil(searchRadius / cellMeters).toNumber() + 1 + cellDistance;

        var top = [];
        for (var ring = 0; ring <= maxRing; ring++) {
            for (var dx = -ring; dx <= ring; dx++) {
                for (var dy = -ring; dy <= ring; dy++) {
                    var adx = dx;
                    if (adx < 0) {
                        adx = -adx;
                    }
                    var ady = dy;
                    if (ady < 0) {
                        ady = -ady;
                    }
                    if (adx != ring && ady != ring) {
                        continue;
                    }
                    var key = (latCell + dx) * 100000 + (lonCell + dy);
                    var pos = findKey(StationData.GRID_KEYS, key);
                    if (pos < 0) {
                        continue;
                    }
                    var start = StationData.GRID_STARTS[pos] as Number;
                    var end = StationData.GRID_STARTS[pos + 1] as Number;
                    for (var k = start; k < end; k++) {
                        var idx = StationData.GRID_INDICES[k] as Number;
                        var sLat = (StationData.LATS[idx] as Number) / 100000.0;
                        var sLon = (StationData.LONS[idx] as Number) / 100000.0;
                        var distance = Geo.distanceMeters(lat, lon, sLat, sLon);
                        if (maxDistance != null && distance > maxDistance) {
                            continue;
                        }
                        if (minDistance != null && distance < minDistance) {
                            continue;
                        }
                        var candidate = {
                            :index => idx,
                            :id => StationData.IDS[idx],
                            :name => StationData.NAMES[idx],
                            :line => StationData.LINES[idx],
                            :lat => StationData.LATS[idx],
                            :lon => StationData.LONS[idx],
                            :distance => distance
                        };
                        if (top.size() < limit) {
                            top.add(candidate);
                            var j = top.size() - 1;
                            while (j > 0 && compare(top[j] as Dictionary, top[j - 1] as Dictionary) < 0) {
                                var tmp = top[j - 1];
                                top[j - 1] = top[j];
                                top[j] = tmp;
                                j--;
                            }
                        } else if (compare(candidate as Dictionary, top[limit - 1] as Dictionary) < 0) {
                            top[limit - 1] = candidate;
                            var j = limit - 1;
                            while (j > 0 && compare(top[j] as Dictionary, top[j - 1] as Dictionary) < 0) {
                                var tmp = top[j - 1];
                                top[j - 1] = top[j];
                                top[j] = tmp;
                                j--;
                            }
                        }
                    }
                }
            }
            if (top.size() >= limit) {
                var worst = top[limit - 1] as Dictionary;
                if (ring * cellMeters > (worst[:distance] as Float)) {
                    break;
                }
            }
        }
        return top;
    }

    function nearestOne(
        lat as Float,
        lon as Float,
        maxDistance as Float?,
        minDistance as Float?
    ) as Dictionary? {
        var cellDeg = StationData.GRID_CELL_DEGREES;
        var latCell = Math.floor(lat / cellDeg).toNumber();
        var lonCell = Math.floor(lon / cellDeg).toNumber();
        var minLat = StationData.GRID_MIN_LAT_CELL;
        var maxLat = StationData.GRID_MAX_LAT_CELL;
        var minLon = StationData.GRID_MIN_LON_CELL;
        var maxLon = StationData.GRID_MAX_LON_CELL;
        var nearestLat = latCell;
        if (nearestLat < minLat) {
            nearestLat = minLat;
        }
        if (nearestLat > maxLat) {
            nearestLat = maxLat;
        }
        var nearestLon = lonCell;
        if (nearestLon < minLon) {
            nearestLon = minLon;
        }
        if (nearestLon > maxLon) {
            nearestLon = maxLon;
        }
        var dLat = latCell - nearestLat;
        if (dLat < 0) {
            dLat = -dLat;
        }
        var dLon = lonCell - nearestLon;
        if (dLon < 0) {
            dLon = -dLon;
        }
        var cellDistance = dLat;
        if (dLon > cellDistance) {
            cellDistance = dLon;
        }
        var cosLat = Math.cos(lat * Math.PI / 180.0);
        if (cosLat < 0.0) {
            cosLat = 0.0;
        }
        var cellMeters = cellDeg * 111000.0 * cosLat;
        var searchRadius = maxDistance;
        if (searchRadius == null) {
            searchRadius = 50000.0;
        }
        if (cellDistance * cellMeters > searchRadius) {
            return null;
        }
        var maxRing = Math.ceil(searchRadius / cellMeters).toNumber() + 1 + cellDistance;

        var bestIndex = -1;
        var bestDistance = 0.0;
        for (var ring = 0; ring <= maxRing; ring++) {
            for (var dx = -ring; dx <= ring; dx++) {
                for (var dy = -ring; dy <= ring; dy++) {
                    var adx = dx;
                    if (adx < 0) {
                        adx = -adx;
                    }
                    var ady = dy;
                    if (ady < 0) {
                        ady = -ady;
                    }
                    if (adx != ring && ady != ring) {
                        continue;
                    }
                    var key = (latCell + dx) * 100000 + (lonCell + dy);
                    var lo = 0;
                    var hi = StationData.GRID_KEYS.size() - 1;
                    var pos = -1;
                    while (lo <= hi) {
                        var mid = (lo + hi) >> 1;
                        var k = StationData.GRID_KEYS[mid] as Number;
                        if (k == key) {
                            pos = mid;
                            break;
                        }
                        if (k < key) {
                            lo = mid + 1;
                        } else {
                            hi = mid - 1;
                        }
                    }
                    if (pos < 0) {
                        continue;
                    }
                    var start = StationData.GRID_STARTS[pos] as Number;
                    var end = StationData.GRID_STARTS[pos + 1] as Number;
                    for (var k = start; k < end; k++) {
                        var idx = StationData.GRID_INDICES[k] as Number;
                        var sLat = (StationData.LATS[idx] as Number) / 100000.0;
                        var sLon = (StationData.LONS[idx] as Number) / 100000.0;
                        var distance = Geo.distanceMeters(lat, lon, sLat, sLon);
                        if (maxDistance != null && distance > maxDistance) {
                            continue;
                        }
                        if (minDistance != null && distance < minDistance) {
                            continue;
                        }
                        if (bestIndex < 0 || distance < bestDistance) {
                            bestIndex = idx;
                            bestDistance = distance;
                        }
                    }
                }
            }
            if (bestIndex >= 0 && ring * cellMeters > bestDistance) {
                break;
            }
        }
        if (bestIndex < 0) {
            return null;
        }
        return {
            :index => bestIndex,
            :id => StationData.IDS[bestIndex],
            :name => StationData.NAMES[bestIndex],
            :line => StationData.LINES[bestIndex],
            :lat => StationData.LATS[bestIndex],
            :lon => StationData.LONS[bestIndex],
            :distance => bestDistance
        };
    }

    function findKey(keys as Array, key as Number) as Number {
        var lo = 0;
        var hi = keys.size() - 1;
        while (lo <= hi) {
            var mid = (lo + hi) >> 1;
            var k = keys[mid] as Number;
            if (k == key) {
                return mid;
            }
            if (k < key) {
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return -1;
    }

    function nearestFromArrays(
        ids as Array,
        lats as Array,
        lons as Array,
        names as Array,
        lines as Array,
        lat as Float,
        lon as Float,
        limit as Number,
        maxDistance as Float?,
        minDistance as Float?
    ) as Array {
        var results = [];
        if (limit <= 0) {
            return results;
        }
        var count = ids.size();
        var keep = limit * 8;
        if (minDistance != null) {
            keep = count;
        }
        var approx = [];
        var cosLat = Math.cos(lat * Math.PI / 180.0);
        for (var i = 0; i < count; i++) {
            var sLat = (lats[i] as Number) / 100000.0;
            var sLon = (lons[i] as Number) / 100000.0;
            var dy = sLat - lat;
            var dx = (sLon - lon) * cosLat;
            var candidate = {
                :index => i,
                :id => ids[i],
                :name => names[i],
                :line => lines[i],
                :lat => lats[i],
                :lon => lons[i],
                :approx => dx * dx + dy * dy
            };
            if (approx.size() < keep) {
                approx.add(candidate);
                var j = approx.size() - 1;
                while (j > 0 && compareApprox(approx[j] as Dictionary, approx[j - 1] as Dictionary) < 0) {
                    var tmp = approx[j - 1];
                    approx[j - 1] = approx[j];
                    approx[j] = tmp;
                    j--;
                }
            } else if (compareApprox(candidate as Dictionary, approx[keep - 1] as Dictionary) < 0) {
                approx[keep - 1] = candidate;
                var j = keep - 1;
                while (j > 0 && compareApprox(approx[j] as Dictionary, approx[j - 1] as Dictionary) < 0) {
                    var tmp = approx[j - 1];
                    approx[j - 1] = approx[j];
                    approx[j] = tmp;
                    j--;
                }
            }
        }
        for (var i = 0; i < approx.size(); i++) {
            var c = approx[i] as Dictionary;
            var sLat = (c[:lat] as Number) / 100000.0;
            var sLon = (c[:lon] as Number) / 100000.0;
            var distance = Geo.distanceMeters(lat, lon, sLat, sLon);
            if (maxDistance != null && distance > maxDistance) {
                continue;
            }
            if (minDistance != null && distance < minDistance) {
                continue;
            }
            c[:distance] = distance;
            results.add(c);
        }
        // Exact re-rank of the small approximate shortlist.
        for (var i = 1; i < results.size(); i++) {
            var j = i;
            while (j > 0 && compare(results[j] as Dictionary, results[j - 1] as Dictionary) < 0) {
                var tmp = results[j - 1];
                results[j - 1] = results[j];
                results[j] = tmp;
                j--;
            }
        }
        if (results.size() > limit) {
            var trimmed = [];
            for (var i = 0; i < limit; i++) {
                trimmed.add(results[i]);
            }
            results = trimmed;
        }
        return results;
    }

    function compareApprox(a as Dictionary, b as Dictionary) as Number {
        var da = a[:approx] as Float;
        var db = b[:approx] as Float;
        if (da < db) {
            return -1;
        }
        if (da > db) {
            return 1;
        }
        var ia = a[:id] as Number;
        var ib = b[:id] as Number;
        if (ia < ib) {
            return -1;
        }
        if (ia > ib) {
            return 1;
        }
        return 0;
    }

    // Distance first, then station ID for deterministic ties.
    function compare(a as Dictionary, b as Dictionary) as Number {
        var da = a[:distance] as Float;
        var db = b[:distance] as Float;
        if (da < db - StationSearch.DISTANCE_EPSILON) {
            return -1;
        }
        if (da > db + StationSearch.DISTANCE_EPSILON) {
            return 1;
        }
        var ia = a[:id] as Number;
        var ib = b[:id] as Number;
        if (ia < ib) {
            return -1;
        }
        if (ia > ib) {
            return 1;
        }
        return 0;
    }
}
