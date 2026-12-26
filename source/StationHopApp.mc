import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.WatchUi;

class StationHopApp extends Application.AppBase {
    private var _view as ProbeView;

    function initialize() {
        AppBase.initialize();
        _view = new ProbeView();
    }

    function onStart(state as Dictionary?) as Void {
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    function onStop(state as Dictionary?) as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function onPosition(info as Position.Info) as Void {
        _view.setPosition(info);
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [_view, new ProbeDelegate(_view)];
    }
}
