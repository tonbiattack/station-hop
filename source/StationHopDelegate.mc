import Toybox.Lang;
import Toybox.WatchUi;

class StationHopDelegate extends WatchUi.InputDelegate {
    private var _state as StationHopState;

    function initialize(state as StationHopState) {
        InputDelegate.initialize();
        _state = state;
    }

    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_UP) {
            if (_state.moveSelection(-1)) {
                WatchUi.requestUpdate();
            }
            return true;
        }
        if (key == WatchUi.KEY_DOWN) {
            if (_state.moveSelection(1)) {
                WatchUi.requestUpdate();
            }
            return true;
        }
        if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
            if (_state.selectCurrent()) {
                WatchUi.requestUpdate();
            }
            return true;
        }
        if (key == WatchUi.KEY_ESC) {
            if (_state.isNavigating()) {
                _state.backToCandidates();
                WatchUi.requestUpdate();
            } else {
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            }
            return true;
        }
        return false;
    }
}
