import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;

module StationHopMode {
    const FREE = "free";
    const HOP = "hop";
    const AUTO = "auto";
    const CONFIRM = "confirm";
    const STOP = "stop";
}

module StationHopMenu {
    const ACTION_MODE = 0;
    const ACTION_EXIT_SAVE = 1;
    const ACTION_EXIT_DISCARD = 2;
    const ACTION_TOGGLE_RECORDING = 3;
    const ACTION_DISTANCE = 4;
    const ACTION_UNVISITED = 5;
    const ACTION_RESET_HISTORY = 6;
    const ACTION_COLLECTION = 7;
    const SIZE = 11;
}

class StationHopState {
    const MAX_CANDIDATE_DISTANCE_M = 50000.0;
    const NEXT_STATION_MAX_DISTANCE_M = 5000.0;
    const HOP_SEARCH_LIMIT = 50;
    const ARRIVAL_REQUIRED_FIXES = 3;
    const ARRIVAL_COOLDOWN_SECONDS = 10;
    const ARRIVAL_NOTICE_SECONDS = 3;

    const MODE_FREE = "free";
    const MODE_HOP = "hop";
    const HOP_AUTO = "auto";
    const HOP_CONFIRM = "confirm";
    const HOP_STOP = "stop";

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

    private var _mode as String = "free";
    private var _hopSetting as String = "auto";
    private var _visited as Dictionary = {};
    private var _arrivalCount as Number = 0;
    private var _arrivalCooldownUntil as Number = 0;
    private var _arrivalNoticeUntil as Number = 0;
    private var _arrivalEvent as Boolean = false;
    private var _arrived as Boolean = false;
    private var _pendingNext as Dictionary? = null;
    private var _hopFinished as Boolean = false;

    private var _modeMenuOpen as Boolean = false;
    private var _modeMenuIndex as Number = 0;

    private var _distanceBand as String = StationHopDistance.ALL;
    private var _distanceMenuOpen as Boolean = false;
    private var _distanceMenuIndex as Number = 0;
    private var _outOfRange as Boolean = false;
    private var _bandEmpty as Boolean = false;

    private var _history as StationHopHistory;
    private var _unvisitedOnly as Boolean = false;
    private var _collectionOpen as Boolean = false;
    private var _collectionScroll as Number = 0;

    function initialize(history as StationHopHistory) {
        _history = history;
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
            } else {
                checkArrival();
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
            } else {
                checkArrival();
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
        _arrivalCount = 0;
        _hopFinished = false;
        _outOfRange = false;
        _bandEmpty = false;
    }

    private function searchCandidates() as Array {
        var max = MAX_CANDIDATE_DISTANCE_M;
        if (_mode.equals(MODE_HOP)) {
            max = NEXT_STATION_MAX_DISTANCE_M;
        }
        var bandMax = StationHopDistance.maxMeters(_distanceBand);
        if (bandMax != null && (bandMax as Float) < max) {
            max = bandMax as Float;
        }
        var min = StationHopDistance.minMeters(_distanceBand);
        var limit = StationSearch.DEFAULT_LIMIT;
        if (_mode.equals(MODE_HOP) || !_distanceBand.equals(StationHopDistance.ALL)) {
            limit = HOP_SEARCH_LIMIT;
        }
        var raw = StationSearch.nearest(
            _lat as Float,
            _lon as Float,
            limit,
            max,
            min
        );
        var filtered = [];
        for (var i = 0; i < raw.size(); i++) {
            var station = raw[i] as Dictionary;
            var id = station[:id] as Number;
            if (_mode.equals(MODE_HOP) && _visited.hasKey(id)) {
                continue;
            }
            if (_unvisitedOnly && isVisited(id)) {
                continue;
            }
            filtered.add(station);
            if (filtered.size() >= StationSearch.DEFAULT_LIMIT) {
                break;
            }
        }
        return filtered;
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
        _candidates = searchCandidates();
        _outOfRange = false;
        _bandEmpty = false;
        if (_candidates.size() == 0) {
            var any = StationSearch.nearest(
                _lat as Float,
                _lon as Float,
                1,
                MAX_CANDIDATE_DISTANCE_M,
                null
            );
            if (any.size() == 0) {
                _outOfRange = true;
            } else if (!_distanceBand.equals(StationHopDistance.ALL)) {
                _bandEmpty = true;
            }
        }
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
        _hopFinished = _mode.equals(MODE_HOP) && _candidates.size() == 0;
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
        _arrived = false;
        _pendingNext = null;
        _hopFinished = false;
        _arrivalCount = 0;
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
        _arrived = false;
        _pendingNext = null;
        _arrivalCount = 0;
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

    // Manual switch in station-hopping mode. The current target is not marked
    // visited; the runner can pick another unvisited station from the list.
    function skipTarget() as Boolean {
        if (!_navigating) {
            return false;
        }
        _navigating = false;
        _target = null;
        _arrived = false;
        _pendingNext = null;
        _arrivalCount = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
        return true;
    }

    private function checkArrival() as Void {
        if (!_navigating || !_mode.equals(MODE_HOP) || _target == null || !_hasFix) {
            _arrivalCount = 0;
            return;
        }
        if (_now < _arrivalCooldownUntil) {
            _arrivalCount = 0;
            return;
        }
        var rel = relativeFor(_target as Dictionary);
        if (rel == null) {
            _arrivalCount = 0;
            return;
        }
        var distance = rel[:distance] as Float;
        if (distance <= Nav.ARRIVAL_RADIUS_M) {
            _arrivalCount = _arrivalCount + 1;
            if (_arrivalCount >= ARRIVAL_REQUIRED_FIXES) {
                onArrival();
            }
        } else {
            _arrivalCount = 0;
        }
    }

    private function onArrival() as Void {
        var target = _target as Dictionary;
        var targetId = target[:id];
        _visited[targetId] = true;
        _history.markVisited(targetId as Number);
        _arrived = true;
        _arrivalCount = 0;
        _arrivalCooldownUntil = _now + ARRIVAL_COOLDOWN_SECONDS;
        _arrivalNoticeUntil = _now + ARRIVAL_NOTICE_SECONDS;
        _arrivalEvent = true;
        if (_hopSetting.equals(HOP_AUTO)) {
            var next = findNextUnvisited();
            if (next != null) {
                _target = next;
                _navigating = true;
                _arrived = false;
                _pendingNext = null;
                _hopFinished = false;
            } else {
                _target = null;
                _navigating = false;
                _pendingNext = null;
                _hopFinished = true;
            }
        } else if (_hopSetting.equals(HOP_CONFIRM)) {
            _pendingNext = findNextUnvisited();
        } else {
            _pendingNext = null;
        }
    }

    private function findNextUnvisited() as Dictionary? {
        if (!_hasFix || _lat == null || _lon == null) {
            return null;
        }
        var candidates = searchCandidates();
        if (candidates.size() > 0) {
            return candidates[0] as Dictionary;
        }
        return null;
    }

    function confirmNext() as Boolean {
        if (!_arrived || !_mode.equals(MODE_HOP) || !_hopSetting.equals(HOP_CONFIRM)) {
            return false;
        }
        if (_pendingNext != null) {
            _target = _pendingNext as Dictionary;
            _navigating = true;
            _arrived = false;
            _pendingNext = null;
            _arrivalCount = 0;
            _hopFinished = false;
            return true;
        }
        _navigating = false;
        _target = null;
        _arrived = false;
        _pendingNext = null;
        _hopFinished = true;
        return true;
    }

    function declineNext() as Boolean {
        if (!_arrived || !_mode.equals(MODE_HOP) || !_hopSetting.equals(HOP_CONFIRM)) {
            return false;
        }
        _navigating = false;
        _target = null;
        _arrived = false;
        _pendingNext = null;
        _arrivalCount = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
        return true;
    }

    function setMode(mode as String, hopSetting as String) as Void {
        _mode = mode;
        _hopSetting = hopSetting;
        _visited = {};
        _target = null;
        _navigating = false;
        _arrivalCount = 0;
        _arrivalCooldownUntil = 0;
        _arrivalNoticeUntil = 0;
        _arrivalEvent = false;
        _arrived = false;
        _pendingNext = null;
        _hopFinished = false;
        _lastSearchLat = null;
        _lastSearchLon = null;
        _lastSearchAt = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
    }

    function openModeMenu() as Void {
        _modeMenuOpen = true;
        if (_mode.equals(MODE_FREE)) {
            _modeMenuIndex = 0;
        } else if (_hopSetting.equals(HOP_AUTO)) {
            _modeMenuIndex = 1;
        } else if (_hopSetting.equals(HOP_CONFIRM)) {
            _modeMenuIndex = 2;
        } else {
            _modeMenuIndex = 3;
        }
    }

    function closeModeMenu() as Void {
        _modeMenuOpen = false;
    }

    function isModeMenuOpen() as Boolean {
        return _modeMenuOpen;
    }

    function moveModeMenu(delta as Number) as Boolean {
        if (!_modeMenuOpen) {
            return false;
        }
        _modeMenuIndex = (_modeMenuIndex + delta + StationHopMenu.SIZE) % StationHopMenu.SIZE;
        return true;
    }

    function getModeMenuIndex() as Number {
        return _modeMenuIndex;
    }

    // Returns the selected menu action. Mode entries return ACTION_MODE;
    // the recording and exit entries return their own action codes.
    function selectModeMenu() as Number {
        if (!_modeMenuOpen) {
            return StationHopMenu.ACTION_MODE;
        }
        var index = _modeMenuIndex;
        _modeMenuOpen = false;
        if (index == 0) {
            setMode(MODE_FREE, HOP_AUTO);
            return StationHopMenu.ACTION_MODE;
        }
        if (index == 1) {
            setMode(MODE_HOP, HOP_AUTO);
            return StationHopMenu.ACTION_MODE;
        }
        if (index == 2) {
            setMode(MODE_HOP, HOP_CONFIRM);
            return StationHopMenu.ACTION_MODE;
        }
        if (index == 3) {
            setMode(MODE_HOP, HOP_STOP);
            return StationHopMenu.ACTION_MODE;
        }
        if (index == 4) {
            return StationHopMenu.ACTION_TOGGLE_RECORDING;
        }
        if (index == 5) {
            return StationHopMenu.ACTION_DISTANCE;
        }
        if (index == 6) {
            return StationHopMenu.ACTION_UNVISITED;
        }
        if (index == 7) {
            return StationHopMenu.ACTION_COLLECTION;
        }
        if (index == 8) {
            return StationHopMenu.ACTION_RESET_HISTORY;
        }
        if (index == 9) {
            return StationHopMenu.ACTION_EXIT_SAVE;
        }
        if (index == 10) {
            return StationHopMenu.ACTION_EXIT_DISCARD;
        }
        return StationHopMenu.ACTION_MODE;
    }

    function openDistanceMenu() as Void {
        _modeMenuOpen = false;
        _distanceMenuOpen = true;
        _distanceMenuIndex = StationHopDistance.indexOf(_distanceBand);
    }

    function closeDistanceMenu() as Void {
        _distanceMenuOpen = false;
    }

    function isDistanceMenuOpen() as Boolean {
        return _distanceMenuOpen;
    }

    function getDistanceMenuIndex() as Number {
        return _distanceMenuIndex;
    }

    function moveDistanceMenu(delta as Number) as Boolean {
        if (!_distanceMenuOpen) {
            return false;
        }
        _distanceMenuIndex = (_distanceMenuIndex + delta + StationHopDistance.SIZE) % StationHopDistance.SIZE;
        return true;
    }

    function selectDistanceMenu() as Boolean {
        if (!_distanceMenuOpen) {
            return false;
        }
        _distanceMenuOpen = false;
        setDistanceBand(StationHopDistance.bandAt(_distanceMenuIndex));
        return true;
    }

    function setDistanceBand(band as String) as Void {
        _distanceBand = band;
        _lastSearchLat = null;
        _lastSearchLon = null;
        _lastSearchAt = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
    }

    function getDistanceBand() as String {
        return _distanceBand;
    }

    function isOutOfRange() as Boolean {
        return _outOfRange;
    }

    function isBandEmpty() as Boolean {
        return _bandEmpty;
    }

    function isVisited(id as Number) as Boolean {
        return _history.isVisited(id) || _visited.hasKey(id);
    }

    function isUnvisitedOnly() as Boolean {
        return _unvisitedOnly;
    }

    function toggleUnvisitedOnly() as Boolean {
        _unvisitedOnly = !_unvisitedOnly;
        _lastSearchLat = null;
        _lastSearchLon = null;
        _lastSearchAt = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
        return _unvisitedOnly;
    }

    function resetHistory() as Boolean {
        _visited = {};
        var ok = _history.clear();
        _hopFinished = false;
        _pendingNext = null;
        _arrived = false;
        _arrivalCount = 0;
        if (_hasFix) {
            refreshCandidates(true);
        }
        return ok;
    }

    function getHistory() as StationHopHistory {
        return _history;
    }

    function openCollection() as Void {
        _modeMenuOpen = false;
        _distanceMenuOpen = false;
        _collectionOpen = true;
        _collectionScroll = 0;
    }

    function closeCollection() as Void {
        _collectionOpen = false;
    }

    function isCollectionOpen() as Boolean {
        return _collectionOpen;
    }

    function getCollectionStats() as Dictionary {
        return StationHopCollection.stats(_history);
    }

    function getCollectionScroll() as Number {
        return _collectionScroll;
    }

    function moveCollection(delta as Number) as Boolean {
        if (!_collectionOpen) {
            return false;
        }
        var maxScroll = StationData.REGION_COUNT - 2;
        if (maxScroll < 0) {
            maxScroll = 0;
        }
        var next = _collectionScroll + delta;
        if (next < 0) {
            next = 0;
        }
        if (next > maxScroll) {
            next = maxScroll;
        }
        _collectionScroll = next;
        return true;
    }

    function consumeArrivalEvent() as Boolean {
        if (!_arrivalEvent) {
            return false;
        }
        _arrivalEvent = false;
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

    function getMode() as String {
        return _mode;
    }

    function getHopSetting() as String {
        return _hopSetting;
    }

    function getVisitedCount() as Number {
        if (_history.isStorageEnabled()) {
            return _history.getCount();
        }
        return _visited.size();
    }

    function isArrived() as Boolean {
        return _arrived;
    }

    function isArrivalNotice() as Boolean {
        return _now < _arrivalNoticeUntil;
    }

    function getPendingNext() as Dictionary? {
        return _pendingNext;
    }

    function isHopFinished() as Boolean {
        return _hopFinished;
    }

    function getArrivalCount() as Number {
        return _arrivalCount;
    }

    function getArrivalCooldownUntil() as Number {
        return _arrivalCooldownUntil;
    }
}
