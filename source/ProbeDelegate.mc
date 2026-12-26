import Toybox.Lang;
import Toybox.WatchUi;

class ProbeDelegate extends WatchUi.InputDelegate {
    private var _view as ProbeView;

    function initialize(view as ProbeView) {
        InputDelegate.initialize();
        _view = view;
    }

    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_UP) {
            _view.setLastKey("UP");
            return true;
        }
        if (key == WatchUi.KEY_DOWN) {
            _view.setLastKey("DOWN");
            return true;
        }
        if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
            _view.setLastKey("START");
            if (_view.isRecording()) {
                _view.stopRecording(true);
            } else {
                _view.startRecording();
            }
            return true;
        }
        if (key == WatchUi.KEY_ESC) {
            _view.setLastKey("BACK");
            if (_view.isRecording()) {
                _view.stopRecording(false);
            } else {
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            }
            return true;
        }
        return false;
    }
}
