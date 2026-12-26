import Toybox.ActivityRecording;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.WatchUi;

class ProbeView extends WatchUi.View {
    private var _info as Position.Info?;
    private var _lastKey as String = "-";
    private var _session as ActivityRecording.Session?;

    function initialize() {
        View.initialize();
    }

    function setPosition(info as Position.Info) as Void {
        _info = info;
        WatchUi.requestUpdate();
    }

    function setLastKey(key as String) as Void {
        _lastKey = key;
        WatchUi.requestUpdate();
    }

    function isRecording() as Boolean {
        return _session != null && _session.isRecording();
    }

    function startRecording() as Void {
        if (_session == null) {
            _session = ActivityRecording.createSession({:name => "Station Hop Probe", :sport => Activity.SPORT_GENERIC});
        }
        _session.start();
        WatchUi.requestUpdate();
    }

    function stopRecording(save as Boolean) as Void {
        if (_session != null) {
            _session.stop();
            if (save) {
                _session.save();
            } else {
                _session.discard();
            }
            _session = null;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.drawText(w / 2, 20, Graphics.FONT_SMALL, "Station Hop 2", Graphics.TEXT_JUSTIFY_CENTER);
        var status = "GPS待機";
        var lat = 0.0;
        var lon = 0.0;
        var hasFix = false;
        var dbg = "info=null";
        var live = Position.getInfo();
        if (live != null) {
            dbg = "live=ok";
            if (live.position != null) {
                var pos = live.position;
                lat = pos.toDegrees()[0];
                lon = pos.toDegrees()[1];
                hasFix = true;
                status = "GPS OK";
            }
        }
        dc.drawText(w / 2, 60, Graphics.FONT_SMALL, status, Graphics.TEXT_JUSTIFY_CENTER);
        if (hasFix) {
            dc.drawText(w / 2, 90, Graphics.FONT_XTINY, lat.format("%.5f"), Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 110, Graphics.FONT_XTINY, lon.format("%.5f"), Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.drawText(w / 2, 150, Graphics.FONT_XTINY, "KEY: " + _lastKey, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 170, Graphics.FONT_XTINY, dbg, Graphics.TEXT_JUSTIFY_CENTER);
        if (isRecording()) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, 180, Graphics.FONT_SMALL, "REC", Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
