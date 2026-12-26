import Toybox.Lang;
import Toybox.Math;

module Geo {
    const EARTH_RADIUS_M = 6371000.0;

    // Great-circle distance in metres (Haversine).
    function distanceMeters(lat1 as Float, lon1 as Float, lat2 as Float, lon2 as Float) as Float {
        var p1 = lat1 * Math.PI / 180.0;
        var p2 = lat2 * Math.PI / 180.0;
        var dp = (lat2 - lat1) * Math.PI / 180.0;
        var dl = (lon2 - lon1) * Math.PI / 180.0;
        var sinDp = Math.sin(dp / 2.0);
        var sinDl = Math.sin(dl / 2.0);
        var a = sinDp * sinDp + Math.cos(p1) * Math.cos(p2) * sinDl * sinDl;
        if (a > 1.0) {
            a = 1.0;
        }
        return 2.0 * EARTH_RADIUS_M * Math.asin(Math.sqrt(a));
    }
}
