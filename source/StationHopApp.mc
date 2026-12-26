import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.WatchUi;

class StationHopApp extends Application.AppBase {
    private var _state as StationHopState;
    private var _view as StationHopView;
    private var _recorder as StationHopRecorder;

    function initialize() {
        AppBase.initialize();
        _state = new StationHopState(new StationHopHistory(true, false));
        _recorder = new StationHopRecorder();
        _view = new StationHopView(_state, _recorder);
    }

    function onStart(state as Dictionary?) as Void {
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    function onStop(state as Dictionary?) as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        _recorder.save();
        _state.getHistory().save();
    }

    function onPosition(info as Position.Info) as Void {
        _view.setPosition(info);
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [_view, new StationHopDelegate(_state, _recorder)];
    }
}
