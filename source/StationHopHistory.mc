import Toybox.Application;
import Toybox.Lang;

// Persistent visited-station history.
//
// Stored as a comma-separated string of stable station IDs plus the
// StationData.DATA_VERSION that produced them. The string for the current
// Kanto/Kansai dataset is about 20 KB, below the 32 KB Connect IQ storage
// value limit. History is only written when a station is newly visited.
class StationHopHistory {
    const STORAGE_KEY = "visited_ids";
    const VERSION_KEY = "visited_version";

    private var _visited as Dictionary = {};
    private var _useStorage as Boolean = true;
    private var _failSave as Boolean = false;
    private var _error as String = "";
    private var _resetNotice as Boolean = false;

    function initialize(useStorage as Boolean, failSave as Boolean) {
        _useStorage = useStorage;
        _failSave = failSave;
        load();
    }

    private function splitIds(text as String) as Array {
        var parts = [];
        var start = 0;
        for (var i = 0; i < text.length(); i++) {
            if (text.substring(i, i + 1).equals(",")) {
                parts.add(text.substring(start, i));
                start = i + 1;
            }
        }
        parts.add(text.substring(start, text.length()));
        return parts;
    }

    function load() as Void {
        _visited = {};
        _error = "";
        _resetNotice = false;
        if (!_useStorage) {
            return;
        }
        try {
            var version = Application.Storage.getValue(VERSION_KEY);
            var stored = Application.Storage.getValue(STORAGE_KEY);
            if (stored == null) {
                return;
            }
            if (!(stored instanceof String)) {
                clearStorage();
                _error = "corrupt";
                _resetNotice = true;
                return;
            }
            if (version == null || !(version instanceof String) || !(version as String).equals(StationData.DATA_VERSION)) {
                clearStorage();
                _resetNotice = true;
                return;
            }
            var text = stored as String;
            if (text.length() == 0) {
                return;
            }
            var parts = splitIds(text);
            var corrupt = false;
            for (var i = 0; i < parts.size(); i++) {
                var token = parts[i] as String;
                var id = token.toNumber();
                if (id == null || !isValidStationId(id as Number)) {
                    corrupt = true;
                    continue;
                }
                _visited[id as Number] = true;
            }
            if (corrupt) {
                _error = "corrupt";
                save();
                _error = "corrupt";
            }
        } catch (e) {
            _visited = {};
            _error = "read_failed";
        }
    }

    function save() as Boolean {
        if (!_useStorage) {
            return true;
        }
        if (_failSave) {
            _error = "storage_full";
            return false;
        }
        try {
            var ids = [];
            var keys = _visited.keys();
            for (var i = 0; i < keys.size(); i++) {
                ids.add(keys[i]);
            }
            ids.sort(null);
            var text = "";
            for (var i = 0; i < ids.size(); i++) {
                if (i > 0) {
                    text += ",";
                }
                text += (ids[i] as Number).toString();
            }
            Application.Storage.setValue(VERSION_KEY, StationData.DATA_VERSION);
            Application.Storage.setValue(STORAGE_KEY, text);
            _error = "";
            return true;
        } catch (e instanceof Lang.StorageFullException) {
            _error = "storage_full";
            return false;
        } catch (e) {
            _error = "save_failed";
            return false;
        }
    }

    function markVisited(id as Number) as Boolean {
        if (!isValidStationId(id)) {
            return false;
        }
        if (_visited.hasKey(id)) {
            return false;
        }
        _visited[id] = true;
        save();
        return true;
    }

    function isVisited(id as Number) as Boolean {
        return _visited.hasKey(id);
    }

    function getCount() as Number {
        return _visited.size();
    }

    function getVisitedIds() as Array {
        var ids = [];
        var keys = _visited.keys();
        for (var i = 0; i < keys.size(); i++) {
            ids.add(keys[i]);
        }
        ids.sort(null);
        return ids;
    }

    function clear() as Boolean {
        _visited = {};
        _resetNotice = false;
        if (!_useStorage) {
            return true;
        }
        try {
            clearStorage();
            _error = "";
            return true;
        } catch (e) {
            _error = "clear_failed";
            return false;
        }
    }

    function hasResetNotice() as Boolean {
        return _resetNotice;
    }

    function consumeResetNotice() as Boolean {
        var notice = _resetNotice;
        _resetNotice = false;
        return notice;
    }

    function getLastError() as String {
        return _error;
    }

    function isStorageEnabled() as Boolean {
        return _useStorage;
    }

    private function clearStorage() as Void {
        Application.Storage.deleteValue(STORAGE_KEY);
        Application.Storage.deleteValue(VERSION_KEY);
    }

    private function isValidStationId(id as Number) as Boolean {
        var lo = 0;
        var hi = StationData.IDS.size() - 1;
        while (lo <= hi) {
            var mid = (lo + hi) / 2;
            var value = StationData.IDS[mid] as Number;
            if (value == id) {
                return true;
            }
            if (value < id) {
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return false;
    }
}
