import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;

// Wraps the Connect IQ FIT recording session.
//
// ActivityRecording.Session has no pause()/resume() methods. The SDK
// documentation defines stop() as pausing the recording and start() as
// resuming it, so this class exposes those operations under those names.
class StationHopRecorder {
    private var _session as ActivityRecording.Session? = null;
    private var _error as String = "";

    function initialize() {
    }

    function start() as Boolean {
        if (_session == null) {
            _session = ActivityRecording.createSession({
                :name => "Station Hop",
                :sport => Activity.SPORT_GENERIC,
                :subSport => Activity.SUB_SPORT_GENERIC
            });
        }
        if (_session == null) {
            _error = "create_failed";
            return false;
        }
        var session = _session as ActivityRecording.Session;
        if (session.isRecording()) {
            return true;
        }
        var ok = session.start();
        if (!ok) {
            _error = "start_failed";
        }
        return ok;
    }

    function pause() as Boolean {
        if (_session == null) {
            return false;
        }
        var session = _session as ActivityRecording.Session;
        if (!session.isRecording()) {
            return true;
        }
        var ok = session.stop();
        if (!ok) {
            _error = "pause_failed";
        }
        return ok;
    }

    function resume() as Boolean {
        return start();
    }

    function togglePause() as Boolean {
        if (isRecording()) {
            pause();
            return false;
        }
        start();
        return true;
    }

    function save() as Boolean {
        if (_session == null) {
            return false;
        }
        var session = _session as ActivityRecording.Session;
        if (session.isRecording()) {
            session.stop();
        }
        var ok = session.save();
        if (!ok) {
            _error = "save_failed";
        }
        _session = null;
        return ok;
    }

    function discard() as Boolean {
        if (_session == null) {
            return false;
        }
        var session = _session as ActivityRecording.Session;
        if (session.isRecording()) {
            session.stop();
        }
        var ok = session.discard();
        if (!ok) {
            _error = "discard_failed";
        }
        _session = null;
        return ok;
    }

    function isRecording() as Boolean {
        if (_session == null) {
            return false;
        }
        return (_session as ActivityRecording.Session).isRecording();
    }

    function hasSession() as Boolean {
        return _session != null;
    }

    function getStatus() as String {
        if (_session == null) {
            return "none";
        }
        if (isRecording()) {
            return "recording";
        }
        return "paused";
    }

    function getError() as String {
        return _error;
    }
}
