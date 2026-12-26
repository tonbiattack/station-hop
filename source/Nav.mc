import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;

module Nav {
    const DIRECTION_FRONT = 0;
    const DIRECTION_RIGHT = 1;
    const DIRECTION_BACK = 2;
    const DIRECTION_LEFT = 3;

    const MAX_FIX_AGE_SECONDS = 10;
    const UPDATE_INTERVAL_MS = 1000;
    const CANDIDATE_REFRESH_METERS = 50.0;
    const CANDIDATE_REFRESH_SECONDS = 15;
    const ARRIVAL_RADIUS_M = 75.0;

    // Initial great-circle bearing from point 1 to point 2, in radians [0, 2*PI).
    function bearingRadians(lat1 as Float, lon1 as Float, lat2 as Float, lon2 as Float) as Float {
        var p1 = lat1 * Math.PI / 180.0;
        var p2 = lat2 * Math.PI / 180.0;
        var dl = (lon2 - lon1) * Math.PI / 180.0;
        var y = Math.sin(dl) * Math.cos(p2);
        var x = Math.cos(p1) * Math.sin(p2) - Math.sin(p1) * Math.cos(p2) * Math.cos(dl);
        return normalizeRadians(Math.atan2(y, x) as Float);
    }

    function bearingDegrees(lat1 as Float, lon1 as Float, lat2 as Float, lon2 as Float) as Float {
        return bearingRadians(lat1, lon1, lat2, lon2) * 180.0 / Math.PI;
    }

    // Normalize an angle to [0, 2*PI).
    function normalizeRadians(angle as Float) as Float {
        var twoPi = 2.0 * Math.PI;
        var a = angle - twoPi * Math.floor(angle / twoPi);
        if (a < 0.0) {
            a += twoPi;
        }
        if (a >= twoPi) {
            a -= twoPi;
        }
        return a;
    }

    // Normalize an angle to [-PI, PI). 0 is ahead, positive is clockwise (right).
    function normalizeSignedRadians(angle as Float) as Float {
        var twoPi = 2.0 * Math.PI;
        var a = angle - twoPi * Math.floor((angle + Math.PI) / twoPi);
        if (a >= Math.PI) {
            a -= twoPi;
        }
        if (a < -Math.PI) {
            a += twoPi;
        }
        return a;
    }

    // Relative angle from current heading to destination bearing.
    function relativeAngleRadians(destinationBearing as Float, heading as Float) as Float {
        return normalizeSignedRadians(destinationBearing - heading);
    }

    // Map a relative angle to one of four screen directions.
    function directionFor(relative as Float) as Number {
        var r = normalizeSignedRadians(relative);
        var quarter = Math.PI / 4.0;
        var threeQuarters = 3.0 * Math.PI / 4.0;
        if (r >= -quarter && r < quarter) {
            return DIRECTION_FRONT;
        }
        if (r >= quarter && r < threeQuarters) {
            return DIRECTION_RIGHT;
        }
        if (r >= threeQuarters || r < -threeQuarters) {
            return DIRECTION_BACK;
        }
        return DIRECTION_LEFT;
    }

    // Format metres as "123 m" below 1 km and "1.8 km" at or above 1 km.
    function formatDistance(meters as Float) as String {
        if (meters < 0.0) {
            meters = 0.0;
        }
        if (meters < 999.5) {
            var m = Math.round(meters).toNumber();
            return Lang.format("$1$ m", [m]);
        }
        var tenths = Math.round(meters / 100.0).toNumber();
        var whole = tenths / 10;
        var fraction = tenths % 10;
        return Lang.format("$1$.$2$ km", [whole, fraction]);
    }

    // Pure validity check for a fix. quality is a Position.QUALITY_* value.
    function fixState(
        hasPosition as Boolean,
        quality as Number,
        whenSeconds as Number?,
        nowSeconds as Number,
        maxAgeSeconds as Number
    ) as Dictionary {
        if (!hasPosition) {
            return { :valid => false, :reason => "no_position", :ageSeconds => null };
        }
        if (quality < Position.QUALITY_USABLE) {
            return { :valid => false, :reason => "low_quality", :ageSeconds => null };
        }
        if (whenSeconds == null) {
            return { :valid => false, :reason => "no_time", :ageSeconds => null };
        }
        var age = nowSeconds - (whenSeconds as Number);
        if (age < 0) {
            age = 0;
        }
        if (age > maxAgeSeconds) {
            return { :valid => false, :reason => "stale", :ageSeconds => age };
        }
        return { :valid => true, :reason => "ok", :ageSeconds => age };
    }

    function isValidFix(info as Position.Info?, nowSeconds as Number, maxAgeSeconds as Number) as Boolean {
        if (info == null) {
            return false;
        }
        if (info.position == null) {
            return false;
        }
        var when = info.when;
        var whenSeconds = null;
        if (when != null) {
            whenSeconds = (when as Time.Moment).value();
        }
        return fixState(true, info.accuracy, whenSeconds, nowSeconds, maxAgeSeconds)[:valid] as Boolean;
    }

    // Compute distance, bearing and relative direction from primitive values.
    function computeRelative(
        lat as Float,
        lon as Float,
        heading as Float?,
        destLat as Float,
        destLon as Float
    ) as Dictionary {
        var distance = Geo.distanceMeters(lat, lon, destLat, destLon);
        var bearing = bearingRadians(lat, lon, destLat, destLon);
        if (heading == null) {
            return {
                :distance => distance,
                :bearing => bearing,
                :relative => null,
                :direction => null,
                :hasHeading => false
            };
        }
        var rel = relativeAngleRadians(bearing, heading as Float);
        return {
            :distance => distance,
            :bearing => bearing,
            :relative => rel,
            :direction => directionFor(rel),
            :hasHeading => true
        };
    }

    // Full navigation state from a Position.Info. Returns valid=false when the fix is unusable.
    function relativeDirection(
        info as Position.Info?,
        destLat as Float,
        destLon as Float,
        nowSeconds as Number,
        maxAgeSeconds as Number
    ) as Dictionary {
        if (info == null) {
            return { :valid => false, :reason => "no_info", :distance => null, :direction => null, :relative => null, :bearing => null };
        }
        if (info.position == null) {
            return { :valid => false, :reason => "no_position", :distance => null, :direction => null, :relative => null, :bearing => null };
        }
        var when = info.when;
        var whenSeconds = null;
        if (when != null) {
            whenSeconds = (when as Time.Moment).value();
        }
        var state = fixState(true, info.accuracy, whenSeconds, nowSeconds, maxAgeSeconds);
        if (!(state[:valid] as Boolean)) {
            return { :valid => false, :reason => state[:reason], :distance => null, :direction => null, :relative => null, :bearing => null };
        }
        var coords = (info.position as Position.Location).toDegrees();
        var lat = coords[0] as Float;
        var lon = coords[1] as Float;
        var result = computeRelative(lat, lon, info.heading, destLat, destLon);
        result[:valid] = true;
        result[:reason] = "ok";
        return result;
    }
}
