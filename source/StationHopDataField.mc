import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.WatchUi;

// Module-level scratch values keep the compute() stack frame small enough
// for the Data Field runtime.
var _pos;
var _coords;
var _lat = 0.0;
var _lon = 0.0;
var _now = 0;
var _nearest;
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

    function compute(info as Activity.Info) as Void {
        _pos = Position.getInfo();
        if (_pos == null || _pos.position == null) {
            _hasFix = false;
            _status = "GPS待機";
            return;
        }
        _coords = (_pos.position as Position.Location).toDegrees();
        _lat = _coords[0] as Float;
        _lon = _coords[1] as Float;
        _now = Time.now().value();
        if (_stationId == null || _now - _lastSearch >= 5) {
            _lastSearch = _now;
            StationSearchOne.queryLat = _lat;
            StationSearchOne.queryLon = _lon;
            StationSearchOne.queryMaxDistance = 5000.0;
            StationSearchOne.queryMinDistance = null;
            _nearest = StationSearchOne.nearestOne();
            if (_nearest == null) {
                _stationId = null;
                _hasFix = false;
                _status = "範囲外";
                return;
            }
            _stationId = _nearest[:index] as Number;
            _stationName = _nearest[:name] as String;
            _stationLat = _nearest[:lat] as Float;
            _stationLon = _nearest[:lon] as Float;
        }
        _rel = Nav.relativeDirection(_pos, _stationLat, _stationLon, Time.now().value(), 10);
        if (!(_rel[:valid] as Boolean)) {
            _hasFix = false;
            _status = "GPS待機";
            return;
        }
        _hasFix = true;
        _distance = _rel[:distance] as Float;
        _direction = _rel[:direction] as Number;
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
        drawArrow(dc, _direction as Number, w / 2, h / 2);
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
