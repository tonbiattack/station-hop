import Toybox.Lang;
import Toybox.WatchUi;

class StationHopDelegate extends WatchUi.InputDelegate {
    private var _state as StationHopState;
    private var _recorder as StationHopRecorder;

    function initialize(state as StationHopState, recorder as StationHopRecorder) {
        InputDelegate.initialize();
        _state = state;
        _recorder = recorder;
    }

    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (_state.isCollectionOpen()) {
            if (key == WatchUi.KEY_UP) {
                _state.moveCollection(-1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_DOWN) {
                _state.moveCollection(1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
                _state.closeCollection();
                WatchUi.requestUpdate();
                return true;
            }
            return true;
        }
        if (_state.isDistanceMenuOpen()) {
            if (key == WatchUi.KEY_UP) {
                _state.moveDistanceMenu(-1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_DOWN) {
                _state.moveDistanceMenu(1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
                _state.selectDistanceMenu();
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_ESC) {
                _state.closeDistanceMenu();
                WatchUi.requestUpdate();
                return true;
            }
            return true;
        }
        if (_state.isModeMenuOpen()) {
            if (key == WatchUi.KEY_UP) {
                _state.moveModeMenu(-1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_DOWN) {
                _state.moveModeMenu(1);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
                var action = _state.selectModeMenu();
                if (action == StationHopMenu.ACTION_TOGGLE_RECORDING) {
                    _recorder.togglePause();
                    WatchUi.requestUpdate();
                    return true;
                }
                if (action == StationHopMenu.ACTION_EXIT_SAVE) {
                    _recorder.save();
                    WatchUi.popView(WatchUi.SLIDE_RIGHT);
                    return true;
                }
                if (action == StationHopMenu.ACTION_EXIT_DISCARD) {
                    _recorder.discard();
                    WatchUi.popView(WatchUi.SLIDE_RIGHT);
                    return true;
                }
                if (action == StationHopMenu.ACTION_DISTANCE) {
                    _state.openDistanceMenu();
                    WatchUi.requestUpdate();
                    return true;
                }
                if (action == StationHopMenu.ACTION_UNVISITED) {
                    _state.toggleUnvisitedOnly();
                    WatchUi.requestUpdate();
                    return true;
                }
                if (action == StationHopMenu.ACTION_COLLECTION) {
                    _state.openCollection();
                    WatchUi.requestUpdate();
                    return true;
                }
                if (action == StationHopMenu.ACTION_RESET_HISTORY) {
                    var dialog = new WatchUi.Confirmation("履歴を初期化しますか？");
                    WatchUi.pushView(
                        dialog,
                        new StationHopResetDelegate(_state),
                        WatchUi.SLIDE_IMMEDIATE
                    );
                    return true;
                }
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_ESC) {
                _state.closeModeMenu();
                WatchUi.requestUpdate();
                return true;
            }
            return true;
        }
        if (key == WatchUi.KEY_MENU || key == WatchUi.KEY_LIGHT) {
            _state.openModeMenu();
            WatchUi.requestUpdate();
            return true;
        }
        if (_state.isArrived()) {
            if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
                if (_state.getHopSetting().equals(StationHopMode.CONFIRM)) {
                    _state.confirmNext();
                } else if (_state.getHopSetting().equals(StationHopMode.STOP)) {
                    _state.skipTarget();
                }
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_ESC) {
                if (_state.getHopSetting().equals(StationHopMode.CONFIRM)) {
                    _state.declineNext();
                    WatchUi.requestUpdate();
                } else {
                    WatchUi.popView(WatchUi.SLIDE_RIGHT);
                }
                return true;
            }
            return false;
        }
        if (_state.isHopFinished()) {
            if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
                _state.setMode(StationHopMode.FREE, StationHopMode.AUTO);
                WatchUi.requestUpdate();
                return true;
            }
            if (key == WatchUi.KEY_ESC) {
                if (_state.isBandEmpty()) {
                    _state.openModeMenu();
                    WatchUi.requestUpdate();
                } else {
                    WatchUi.popView(WatchUi.SLIDE_RIGHT);
                }
                return true;
            }
            return false;
        }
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
                _state.openModeMenu();
                WatchUi.requestUpdate();
            }
            return true;
        }
        return false;
    }
}

class StationHopResetDelegate extends WatchUi.ConfirmationDelegate {
    private var _state as StationHopState;

    function initialize(state as StationHopState) {
        ConfirmationDelegate.initialize();
        _state = state;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            _state.resetHistory();
        }
        return true;
    }
}
