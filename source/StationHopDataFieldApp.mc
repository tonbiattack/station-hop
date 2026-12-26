import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Data Field apps are launched through an Application.AppBase entry point.
// The entry class returns the DataField view; the view itself is not the app.
class StationHopDataFieldApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new $.StationHopDataField()];
    }
}
