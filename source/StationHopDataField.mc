import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;
import Toybox.WatchUi;

// Module-level scratch values keep the compute() stack frame small enough
// for the Data Field runtime.
var _lat = 0.0;
var _lon = 0.0;
var _now = 0;
var _rel;

// Minimal Data Field prototype: shows the nearest station, a relative arrow,
// and the straight-line distance while a standard Garmin activity records.
class StationHopDataField extends WatchUi.DataField {
    private var _stationId as Number? = null;
    private var _stationName as String = "";
    private var _stationLat as Float = 0.0;
    private var _stationLon as Float = 0.0;
    private var _distance as Float? = null;
    private var _direction as Number? = null;
    private var _hasFix as Boolean = false;
    private var _status as String = "GPS待機";
    private var _lastSearch as Number = 0;

    function initialize() {
        DataField.initialize();
    }

    function getLatLon() as Array? {
        var pos = Position.getInfo();
        if (pos == null || pos.position == null) {
            return null;
        }
        return (pos.position as Position.Location).toDegrees();
    }

    function compute(info as Activity.Info) as Void {
        var loc = info.currentLocation;
        if (loc == null) {
            _hasFix = false;
            _status = "GPS待機";
            return;
        }
        var coords = (loc as Position.Location).toDegrees();
        _lat = coords[0] as Float;
        _lon = coords[1] as Float;
        coords = null;
        _now = Time.now().value();
        if (_lastSearch == 0 || _now - _lastSearch >= 5) {
            _lastSearch = _now;
            StationSearchOne.queryLat = _lat;
            StationSearchOne.queryLon = _lon;
            StationSearchOne.queryMaxDistance = 5000.0;
            StationSearchOne.queryMinDistance = null;
            StationSearchOne.cellDeg = StationData.GRID_CELL_DEGREES;
            StationSearchOne.latCell = Math.floor(_lat / StationSearchOne.cellDeg).toNumber();
            StationSearchOne.lonCell = Math.floor(_lon / StationSearchOne.cellDeg).toNumber();
            StationSearchOne.bestIndex = -1;
            StationSearchOne.bestDistance = 0.0;
            StationSearchOne.dx = -1;
            while (StationSearchOne.dx <= 1) {
                StationSearchOne.dy = -1;
                while (StationSearchOne.dy <= 1) {
                    StationSearchOne.key = (StationSearchOne.latCell + StationSearchOne.dx) * 100000 + (StationSearchOne.lonCell + StationSearchOne.dy);
                    StationSearchOne.lo = 0;
                    StationSearchOne.hi = StationData.GRID_KEYS.size() - 1;
                    StationSearchOne.pos = -1;
                    while (StationSearchOne.lo <= StationSearchOne.hi) {
                        StationSearchOne.mid = (StationSearchOne.lo + StationSearchOne.hi) >> 1;
                        StationSearchOne.midKey = StationData.GRID_KEYS[StationSearchOne.mid] as Number;
                        if (StationSearchOne.midKey == StationSearchOne.key) {
                            StationSearchOne.pos = StationSearchOne.mid;
                            break;
                        }
                        if (StationSearchOne.midKey < StationSearchOne.key) {
                            StationSearchOne.lo = StationSearchOne.mid + 1;
                        } else {
                            StationSearchOne.hi = StationSearchOne.mid - 1;
                        }
                    }
                    if (StationSearchOne.pos >= 0) {
                        StationSearchOne.start = StationData.GRID_STARTS[StationSearchOne.pos] as Number;
                        StationSearchOne.end = StationData.GRID_STARTS[StationSearchOne.pos + 1] as Number;
                        StationSearchOne.k = StationSearchOne.start;
                        while (StationSearchOne.k < StationSearchOne.end) {
                            StationSearchOne.idx = StationData.GRID_INDICES[StationSearchOne.k] as Number;
                            StationSearchOne.sLat = (StationData.LATS[StationSearchOne.idx] as Number) / 100000.0;
                            StationSearchOne.sLon = (StationData.LONS[StationSearchOne.idx] as Number) / 100000.0;
                            StationSearchOne.distance = Geo.distanceMeters(_lat, _lon, StationSearchOne.sLat, StationSearchOne.sLon);
                            if (StationSearchOne.distance <= 5000.0) {
                                if (StationSearchOne.bestIndex < 0 || StationSearchOne.distance < StationSearchOne.bestDistance) {
                                    StationSearchOne.bestIndex = StationSearchOne.idx;
                                    StationSearchOne.bestDistance = StationSearchOne.distance;
                                }
                            }
                            StationSearchOne.k++;
                        }
                    }
                    StationSearchOne.dy++;
                }
                StationSearchOne.dx++;
            }
            if (StationSearchOne.bestIndex < 0) {
                _stationId = null;
                _hasFix = false;
                _status = "範囲外";
                return;
            }
            _stationId = StationSearchOne.bestIndex;
            _stationName = StationSearchOne.nameAt(StationSearchOne.bestIndex);
            _stationLat = (StationData.LATS[StationSearchOne.bestIndex] as Number) / 100000.0;
            _stationLon = (StationData.LONS[StationSearchOne.bestIndex] as Number) / 100000.0;
        }
        _rel = Nav.computeRelative(_lat, _lon, info.currentHeading, _stationLat, _stationLon);
        _hasFix = true;
        _distance = _rel[:distance] as Float;
        if (_rel[:hasHeading] as Boolean) {
            _direction = _rel[:direction] as Number;
        } else {
            _direction = null;
        }
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (!_hasFix) {
            dc.drawText(
                w / 2,
                h / 2,
                Graphics.FONT_XTINY,
                _status,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
            return;
        }
        var name = _stationName;
        if (w < 200 && name.length() > 4) {
            name = name.substring(0, 4);
        }
        dc.drawText(w / 2, 2, Graphics.FONT_XTINY, name, Graphics.TEXT_JUSTIFY_CENTER);
        if (_direction != null) {
            drawArrow(dc, _direction as Number, w / 2, h / 2);
        }
        dc.drawText(
            w / 2,
            h - 22,
            Graphics.FONT_XTINY,
            Nav.formatDistance(_distance as Float),
            Graphics.TEXT_JUSTIFY_CENTER
        );
    }

    private function drawArrow(dc as Dc, direction as Number, cx as Number, cy as Number) as Void {
        var len = 18;
        var head = 7;
        dc.setPenWidth(3);
        if (direction == Nav.DIRECTION_FRONT) {
            dc.drawLine(cx, cy + len, cx, cy - len);
            dc.drawLine(cx, cy - len, cx - head, cy - len + head);
            dc.drawLine(cx, cy - len, cx + head, cy - len + head);
        } else if (direction == Nav.DIRECTION_RIGHT) {
            dc.drawLine(cx - len, cy, cx + len, cy);
            dc.drawLine(cx + len, cy, cx + len - head, cy - head);
            dc.drawLine(cx + len, cy, cx + len - head, cy + head);
        } else if (direction == Nav.DIRECTION_BACK) {
            dc.drawLine(cx, cy - len, cx, cy + len);
            dc.drawLine(cx, cy + len, cx - head, cy + len - head);
            dc.drawLine(cx, cy + len, cx + head, cy + len - head);
        } else {
            dc.drawLine(cx + len, cy, cx - len, cy);
            dc.drawLine(cx - len, cy, cx - len + head, cy - head);
            dc.drawLine(cx - len, cy, cx - len + head, cy + head);
        }
        dc.setPenWidth(1);
    }
}
