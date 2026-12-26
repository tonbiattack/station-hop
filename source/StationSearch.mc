import Toybox.Lang;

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
    function nearest(lat as Float, lon as Float, limit as Number, maxDistance as Float?) as Array {
        return _getImpl().nearest(lat, lon, limit, maxDistance);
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
        maxDistance as Float?
    ) as Array {
        return _getImpl().nearestFromArrays(ids, lats, lons, names, lines, lat, lon, limit, maxDistance);
    }
}

class StationSearchImpl {
    function nearest(lat as Float, lon as Float, limit as Number, maxDistance as Float?) as Array {
        return nearestFromArrays(
            StationData.IDS,
            StationData.LATS,
            StationData.LONS,
            StationData.NAMES,
            StationData.LINES,
            lat,
            lon,
            limit,
            maxDistance
        );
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
        maxDistance as Float?
    ) as Array {
        var results = [];
        if (limit <= 0) {
            return results;
        }
        var count = ids.size();
        for (var i = 0; i < count; i++) {
            var sLat = (lats[i] as Number) / 100000.0;
            var sLon = (lons[i] as Number) / 100000.0;
            var distance = Geo.distanceMeters(lat, lon, sLat, sLon);
            if (maxDistance != null && distance > maxDistance) {
                continue;
            }
            var candidate = {
                :index => i,
                :id => ids[i],
                :name => names[i],
                :line => lines[i],
                :lat => lats[i],
                :lon => lons[i],
                :distance => distance
            };
            if (results.size() < limit) {
                results.add(candidate);
                var j = results.size() - 1;
                while (j > 0 && compare(results[j] as Dictionary, results[j - 1] as Dictionary) < 0) {
                    var tmp = results[j - 1];
                    results[j - 1] = results[j];
                    results[j] = tmp;
                    j--;
                }
            } else if (compare(candidate as Dictionary, results[limit - 1] as Dictionary) < 0) {
                results[limit - 1] = candidate;
                var j = limit - 1;
                while (j > 0 && compare(results[j] as Dictionary, results[j - 1] as Dictionary) < 0) {
                    var tmp = results[j - 1];
                    results[j - 1] = results[j];
                    results[j] = tmp;
                    j--;
                }
            }
        }
        return results;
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
