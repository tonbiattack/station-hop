import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;

class StationHopState {
    const MAX_CANDIDATE_DISTANCE_M = 50000.0;

    private var _lat as Float?;
    private var _lon as Float?;
    private var _heading as Float?;
    private var _hasFix as Boolean = false;
    private var _reason as String = "no_fix";
    private var _candidates as Array = [];
    private var _selectedIndex as Number = 0;
    private var _target as Dictionary? = null;
    private var _navigating as Boolean = false;
    private var _lastSearchLat as Float? = null;
    private var _lastSearchLon as Float? = null;
    private var _lastSearchAt as Number = 0;
    private var _now as Number = 0;

    function initialize() {
    }

    // Update from a live Position.Info. Invalid or stale fixes never replace the
    // last valid position; they only mark the fix as unavailable.
    function update(info as Position.Info?, nowSeconds as Number) as Void {
        _now = nowSeconds;
        if (Nav.isValidFix(info, nowSeconds, Nav.MAX_FIX_AGE_SECONDS)) {
            var live = info as Position.Info;
            var coords = (live.position as Position.Location).toDegrees();
            _lat = coords[0] as Float;
            _lon = coords[1] as Float;
            _heading = live.heading;
            _hasFix = true;
            _reason = "ok";
            if (!_navigating) {
                refreshCandidates(false);
            }
            return;
        }
        _hasFix = false;
        _reason = fixReason(info, nowSeconds);
        clearCandidates();
    }

    // Primitive update used by unit tests and by callers that already validated a fix.
    function updateFix(
        lat as Float,
        lon as Float,
        heading as Float?,
        valid as Boolean,
        nowSeconds as Number
    ) as Void {
        _now = nowSeconds;
        if (valid) {
            _lat = lat;
            _lon = lon;
            _heading = heading;
            _hasFix = true;
            _reason = "ok";
            if (!_navigating) {
                refreshCandidates(false);
            }
            return;
        }
        _hasFix = false;
        _reason = "no_fix";
        clearCandidates();
    }

    private function fixReason(info as Position.Info?, nowSeconds as Number) as String {
        if (info == null) {
            return "no_info";
        }
        if (info.position == null) {
            return "no_position";
        }
        var when = info.when;
        var whenSeconds = null;
        if (when != null) {
            whenSeconds = (when as Time.Moment).value();
        }
        return Nav.fixState(true, info.accuracy, whenSeconds, nowSeconds, Nav.MAX_FIX_AGE_SECONDS)[:reason] as String;
    }

    private function clearCandidates() as Void {
        _candidates = [];
        _selectedIndex = 0;
        _lastSearchLat = null;
        _lastSearchLon = null;
        _lastSearchAt = 0;
    }

    // Re-search when the runner has moved 50 m or 15 seconds have passed.
    // The selected station ID is preserved across reordering.
    function refreshCandidates(force as Boolean) as Void {
        if (!_hasFix || _lat == null || _lon == null) {
            return;
        }
        var should = force || _lastSearchLat == null || _lastSearchLon == null;
        if (!should) {
            var moved = Geo.distanceMeters(
                _lat as Float,
                _lon as Float,
                _lastSearchLat as Float,
                _lastSearchLon as Float
            );
            should = moved >= Nav.CANDIDATE_REFRESH_METERS
                || (_now - _lastSearchAt) >= Nav.CANDIDATE_REFRESH_SECONDS;
        }
        if (!should) {
            return;
        }
        var oldId = null;
        if (_candidates.size() > 0 && _selectedIndex >= 0 && _selectedIndex < _candidates.size()) {
            oldId = (_candidates[_selectedIndex] as Dictionary)[:id];
        }
        _candidates = StationSearch.nearest(
            _lat as Float,
            _lon as Float,
            StationSearch.DEFAULT_LIMIT,
            MAX_CANDIDATE_DISTANCE_M
        );
        _lastSearchLat = _lat;
        _lastSearchLon = _lon;
        _lastSearchAt = _now;
        _selectedIndex = 0;
        if (oldId != null) {
            for (var i = 0; i < _candidates.size(); i++) {
                if ((_candidates[i] as Dictionary)[:id] == oldId) {
                    _selectedIndex = i;
                    break;
                }
            }
        }
        if (_selectedIndex >= _candidates.size()) {
            _selectedIndex = _candidates.size() - 1;
        }
        if (_selectedIndex < 0) {
            _selectedIndex = 0;
        }
    }

    function moveSelection(delta as Number) as Boolean {
        if (_navigating || _candidates.size() == 0) {
            return false;
        }
        var n = _candidates.size();
        _selectedIndex = (_selectedIndex + delta + n) % n;
        return true;
    }

    function selectCurrent() as Boolean {
        if (_navigating || _candidates.size() == 0) {
            return false;
        }
        if (_selectedIndex < 0 || _selectedIndex >= _candidates.size()) {
            return false;
        }
        _target = _candidates[_selectedIndex] as Dictionary;
        _navigating = true;
        return true;
    }

    function backToCandidates() as Boolean {
        if (!_navigating) {
            return false;
        }
        var targetId = null;
        if (_target != null) {
            targetId = (_target as Dictionary)[:id];
        }
        _navigating = false;
        _target = null;
        if (_hasFix) {
            refreshCandidates(true);
            if (targetId != null) {
                for (var i = 0; i < _candidates.size(); i++) {
                    if ((_candidates[i] as Dictionary)[:id] == targetId) {
                        _selectedIndex = i;
                        break;
                    }
                }
            }
        }
        return true;
    }

    private function relativeFor(station as Dictionary) as Dictionary? {
        if (!_hasFix || _lat == null || _lon == null) {
            return null;
        }
        var sLat = (station[:lat] as Number) / 100000.0;
        var sLon = (station[:lon] as Number) / 100000.0;
        return Nav.computeRelative(
            _lat as Float,
            _lon as Float,
            _heading,
            sLat,
            sLon
        );
    }

    function getCandidateRelative(index as Number) as Dictionary? {
        if (index < 0 || index >= _candidates.size()) {
            return null;
        }
        return relativeFor(_candidates[index] as Dictionary);
    }

    function getTargetRelative() as Dictionary? {
        if (_target == null) {
            return null;
        }
        return relativeFor(_target as Dictionary);
    }

    function getCandidates() as Array {
        return _candidates;
    }

    function getSelectedIndex() as Number {
        return _selectedIndex;
    }

    function getTarget() as Dictionary? {
        return _target;
    }

    function isNavigating() as Boolean {
        return _navigating;
    }

    function hasFix() as Boolean {
        return _hasFix;
    }

    function getReason() as String {
        return _reason;
    }

    function getLat() as Float? {
        return _lat;
    }

    function getLon() as Float? {
        return _lon;
    }

    function getHeading() as Float? {
        return _heading;
    }

    function getLastSearchAt() as Number {
        return _lastSearchAt;
    }
}
