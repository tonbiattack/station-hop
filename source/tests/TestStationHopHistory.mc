import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
function testHistoryEmpty(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var history = new StationHopHistory(true, false);
    Test.assertEqual(history.getCount(), 0);
    Test.assert(!history.isVisited(1589));
    Test.assertEqual(history.getLastError(), "");
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryMarkVisited(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var history = new StationHopHistory(true, false);
    Test.assert(history.markVisited(1589));
    Test.assert(!history.markVisited(1589));
    Test.assertEqual(history.getCount(), 1);
    Test.assert(history.isVisited(1589));
    Test.assert(!history.markVisited(999999));
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryPersistence(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var first = new StationHopHistory(true, false);
    first.markVisited(1589);
    first.markVisited(1591);
    var second = new StationHopHistory(true, false);
    Test.assertEqual(second.getCount(), 2);
    Test.assert(second.isVisited(1589));
    Test.assert(second.isVisited(1591));
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistorySaveFailure(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var history = new StationHopHistory(true, true);
    Test.assert(history.markVisited(1589));
    Test.assertEqual(history.getLastError(), "storage_full");
    Test.assert(history.isVisited(1589));
    Test.assertEqual(history.getCount(), 1);
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryVersionMismatch(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    Application.Storage.setValue("visited_version", "old");
    Application.Storage.setValue("visited_ids", "1589");
    var history = new StationHopHistory(true, false);
    Test.assertEqual(history.getCount(), 0);
    Test.assert(history.hasResetNotice());
    Test.assert(history.consumeResetNotice());
    Test.assert(!history.hasResetNotice());
    Test.assert(Application.Storage.getValue("visited_ids") == null);
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryCorrupt(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    Application.Storage.setValue("visited_version", StationData.DATA_VERSION);
    Application.Storage.setValue("visited_ids", "1589,abc,999999");
    var history = new StationHopHistory(true, false);
    Test.assertEqual(history.getCount(), 1);
    Test.assert(history.isVisited(1589));
    Test.assertEqual(history.getLastError(), "corrupt");
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryClear(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var history = new StationHopHistory(true, false);
    history.markVisited(1589);
    Test.assert(history.clear());
    Test.assertEqual(history.getCount(), 0);
    Test.assert(!history.isVisited(1589));
    Test.assert(Application.Storage.getValue("visited_ids") == null);
    Application.Storage.clearValues();
    return true;
}

(:test)
function testHistoryDisabled(logger as Test.Logger) as Boolean {
    var history = new StationHopHistory(false, false);
    Test.assert(history.markVisited(1589));
    Test.assertEqual(history.getCount(), 1);
    Test.assert(history.save());
    Test.assert(history.clear());
    Test.assertEqual(history.getCount(), 0);
    return true;
}

(:test)
function testStateUnvisitedOnly(logger as Test.Logger) as Boolean {
    var state = newState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    var first = state.getCandidates()[0] as Dictionary;
    var id = first[:id] as Number;
    state.getHistory().markVisited(id);
    Test.assert(state.isVisited(id));
    Test.assert(!state.isUnvisitedOnly());
    Test.assert(state.toggleUnvisitedOnly());
    Test.assert(state.isUnvisitedOnly());
    var candidates = state.getCandidates();
    for (var i = 0; i < candidates.size(); i++) {
        Test.assert((candidates[i] as Dictionary)[:id] != id);
    }
    Test.assert(!state.toggleUnvisitedOnly());
    Test.assert(!state.isUnvisitedOnly());
    return true;
}

(:test)
function testStateResetHistory(logger as Test.Logger) as Boolean {
    var state = newState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    var first = state.getCandidates()[0] as Dictionary;
    var id = first[:id] as Number;
    state.getHistory().markVisited(id);
    Test.assert(state.isVisited(id));
    Test.assert(state.resetHistory());
    Test.assert(!state.isVisited(id));
    Test.assertEqual(state.getVisitedCount(), 0);
    return true;
}

(:test)
function testStatePersistentCount(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var history = new StationHopHistory(true, false);
    var state = new StationHopState(history);
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    var first = state.getCandidates()[0] as Dictionary;
    history.markVisited(first[:id] as Number);
    Test.assertEqual(state.getVisitedCount(), 1);
    Application.Storage.clearValues();
    return true;
}
