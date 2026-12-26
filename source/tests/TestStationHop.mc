import Toybox.Lang;
import Toybox.Test;

(:test)
function testStateInitial(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    Test.assert(!state.hasFix());
    Test.assertEqual(state.getReason(), "no_fix");
    Test.assertEqual(state.getCandidates().size(), 0);
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    return true;
}

(:test)
function testStateLoadsTokyo(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.hasFix());
    Test.assertEqual(state.getReason(), "ok");
    var candidates = state.getCandidates();
    Test.assertEqual(candidates.size(), 10);
    Test.assertEqual((candidates[0] as Dictionary)[:name], "東京");
    var rel = state.getCandidateRelative(0);
    Test.assert(rel != null);
    Test.assert((rel as Dictionary)[:hasHeading] as Boolean);
    Test.assert((rel as Dictionary)[:distance] as Float < 100.0);
    return true;
}

(:test)
function testStateSelectionWrap(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.moveSelection(-1));
    Test.assertEqual(state.getSelectedIndex(), 9);
    Test.assert(state.moveSelection(1));
    Test.assertEqual(state.getSelectedIndex(), 0);
    return true;
}

(:test)
function testStateSelectAndBack(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.moveSelection(2);
    var id = (state.getCandidates()[2] as Dictionary)[:id];
    Test.assert(state.selectCurrent());
    Test.assert(state.isNavigating());
    Test.assertEqual((state.getTarget() as Dictionary)[:id], id);
    Test.assert(state.getTargetRelative() != null);
    Test.assert(state.backToCandidates());
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    Test.assertEqual((state.getCandidates()[state.getSelectedIndex()] as Dictionary)[:id], id);
    return true;
}

(:test)
function testStateRefreshPreservesSelection(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    var id = (state.getCandidates()[0] as Dictionary)[:id];
    state.updateFix(35.681236 + 0.0006, 139.767125, 0.0, true, 1005);
    Test.assertEqual(state.getLastSearchAt(), 1005);
    Test.assertEqual((state.getCandidates()[state.getSelectedIndex()] as Dictionary)[:id], id);
    return true;
}

(:test)
function testStateNoRefreshWithinThreshold(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    var last = state.getLastSearchAt();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1010);
    Test.assertEqual(state.getLastSearchAt(), last);
    return true;
}

(:test)
function testStateRefreshByTime(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.updateFix(35.681236, 139.767125, 0.0, true, 1016);
    Test.assertEqual(state.getLastSearchAt(), 1016);
    return true;
}

(:test)
function testStateRefreshByDistance(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.updateFix(35.681236 + 0.0006, 139.767125, 0.0, true, 1005);
    Test.assertEqual(state.getLastSearchAt(), 1005);
    return true;
}

(:test)
function testStateInvalidFixClearsCandidates(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.updateFix(0.0, 0.0, null, false, 1005);
    Test.assert(!state.hasFix());
    Test.assertEqual(state.getReason(), "no_fix");
    Test.assertEqual(state.getCandidates().size(), 0);
    return true;
}

(:test)
function testStateInvalidFixKeepsTarget(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.selectCurrent());
    state.updateFix(0.0, 0.0, null, false, 1005);
    Test.assert(state.isNavigating());
    Test.assert(state.getTarget() != null);
    Test.assert(state.getTargetRelative() == null);
    return true;
}

(:test)
function testStateBackAfterInvalidFix(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.selectCurrent());
    state.updateFix(0.0, 0.0, null, false, 1005);
    Test.assert(state.backToCandidates());
    Test.assert(!state.isNavigating());
    Test.assertEqual(state.getCandidates().size(), 0);
    state.updateFix(35.681236, 139.767125, 0.0, true, 1010);
    Test.assertEqual(state.getCandidates().size(), 10);
    return true;
}

(:test)
function testStateNoRefreshWhileNavigating(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.selectCurrent());
    var last = state.getLastSearchAt();
    state.updateFix(35.681236 + 0.0006, 139.767125, 0.0, true, 1016);
    Test.assertEqual(state.getLastSearchAt(), last);
    Test.assert(state.isNavigating());
    return true;
}

(:test)
function testStateOutOfRange(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(0.0, 0.0, 0.0, true, 1000);
    Test.assert(state.hasFix());
    Test.assertEqual(state.getReason(), "ok");
    Test.assertEqual(state.getCandidates().size(), 0);
    return true;
}

(:test)
function testStateNoHeading(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, null, true, 1000);
    var rel = state.getCandidateRelative(0);
    Test.assert(rel != null);
    Test.assert(!((rel as Dictionary)[:hasHeading] as Boolean));
    Test.assert((rel as Dictionary)[:direction] == null);
    return true;
}

(:test)
function testStateUpdateNullInfo(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.update(null, 1000);
    Test.assert(!state.hasFix());
    Test.assertEqual(state.getReason(), "no_info");
    return true;
}

(:test)
function testStateEmptySelection(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    Test.assert(!state.moveSelection(1));
    Test.assert(!state.selectCurrent());
    Test.assert(!state.backToCandidates());
    return true;
}

(:test)
function testStateTargetRelative(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    Test.assert(state.selectCurrent());
    var rel = state.getTargetRelative();
    Test.assert(rel != null);
    Test.assert((rel as Dictionary)[:distance] as Float < 100.0);
    Test.assert((rel as Dictionary)[:hasHeading] as Boolean);
    return true;
}

(:test)
function testHopModeStartsNearestUnvisited(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assertEqual(state.getMode(), StationHopMode.HOP);
    Test.assertEqual(state.getHopSetting(), StationHopMode.AUTO);
    Test.assertEqual(state.getCandidates().size(), 10);
    Test.assertEqual((state.getCandidates()[0] as Dictionary)[:name], "東京");
    Test.assert(state.selectCurrent());
    Test.assert(state.isNavigating());
    return true;
}

(:test)
function testHopTargetStableWhileNavigating(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var targetId = (state.getTarget() as Dictionary)[:id] as Number;
    // A new fix near a different station must not replace the chosen target.
    state.updateFix(35.658970, 139.701600, 0.0, true, 1001);
    Test.assert(state.isNavigating());
    Test.assertEqual((state.getTarget() as Dictionary)[:id], targetId);
    return true;
}

(:test)
function testHopArrivalAutoSwitches(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetId = target[:id] as Number;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    Test.assert(!state.isArrived());
    Test.assertEqual(state.getArrivalCount(), 1);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    Test.assertEqual(state.getArrivalCount(), 2);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.isVisited(targetId));
    Test.assertEqual(state.getVisitedCount(), 1);
    Test.assert(state.isNavigating());
    Test.assert(state.getTarget() != null);
    Test.assert((state.getTarget() as Dictionary)[:id] != targetId);
    Test.assert(state.isArrivalNotice());
    Test.assert(state.consumeArrivalEvent());
    Test.assert(!state.consumeArrivalEvent());
    return true;
}

(:test)
function testHopArrivalCooldown(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assertEqual(state.getVisitedCount(), 1);
    var next = state.getTarget() as Dictionary;
    var nextLat = (next[:lat] as Number) / 100000.0;
    var nextLon = (next[:lon] as Number) / 100000.0;
    state.updateFix(nextLat, nextLon, 0.0, true, 1004);
    state.updateFix(nextLat, nextLon, 0.0, true, 1005);
    state.updateFix(nextLat, nextLon, 0.0, true, 1006);
    Test.assertEqual(state.getVisitedCount(), 1);
    state.updateFix(nextLat, nextLon, 0.0, true, 1014);
    state.updateFix(nextLat, nextLon, 0.0, true, 1015);
    state.updateFix(nextLat, nextLon, 0.0, true, 1016);
    Test.assertEqual(state.getVisitedCount(), 2);
    return true;
}

(:test)
function testHopGpsLossStopsArrival(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(0.0, 0.0, null, false, 1003);
    Test.assertEqual(state.getArrivalCount(), 0);
    state.updateFix(targetLat, targetLon, 0.0, true, 1004);
    state.updateFix(targetLat, targetLon, 0.0, true, 1005);
    Test.assertEqual(state.getVisitedCount(), 0);
    state.updateFix(targetLat, targetLon, 0.0, true, 1006);
    Test.assertEqual(state.getVisitedCount(), 1);
    return true;
}

(:test)
function testHopConfirmMode(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.CONFIRM);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetId = target[:id] as Number;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.isArrived());
    Test.assert(state.isNavigating());
    Test.assertEqual((state.getTarget() as Dictionary)[:id], targetId);
    Test.assertEqual(state.getVisitedCount(), 1);
    Test.assert(state.getPendingNext() != null);
    var next = state.getPendingNext() as Dictionary;
    Test.assert(state.confirmNext());
    Test.assert(!state.isArrived());
    Test.assert(state.isNavigating());
    Test.assertEqual((state.getTarget() as Dictionary)[:id], next[:id]);
    return true;
}

(:test)
function testHopConfirmDecline(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.CONFIRM);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetId = target[:id] as Number;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.declineNext());
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    Test.assert(!state.isArrived());
    Test.assert(state.getCandidates().size() > 0);
    Test.assert(!state.isVisited((state.getCandidates()[0] as Dictionary)[:id] as Number));
    Test.assert(state.isVisited(targetId));
    return true;
}

(:test)
function testHopStopMode(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.STOP);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetId = target[:id] as Number;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.isArrived());
    Test.assert(state.isNavigating());
    Test.assertEqual((state.getTarget() as Dictionary)[:id], targetId);
    Test.assert(state.getPendingNext() == null);
    Test.assert(state.skipTarget());
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    Test.assert(state.getCandidates().size() > 0);
    return true;
}

(:test)
function testHopVisitedExcludedFromCandidates(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.backToCandidates());
    var candidates = state.getCandidates();
    Test.assert(candidates.size() > 0);
    for (var i = 0; i < candidates.size(); i++) {
        Test.assert(!state.isVisited((candidates[i] as Dictionary)[:id] as Number));
    }
    return true;
}

(:test)
function testHopNoCandidatesFinishes(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(0.0, 0.0, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.isHopFinished());
    Test.assertEqual(state.getCandidates().size(), 0);
    return true;
}

(:test)
function testHopModeMenu(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.openModeMenu();
    Test.assert(state.isModeMenuOpen());
    Test.assertEqual(state.getModeMenuIndex(), 0);
    Test.assert(state.moveModeMenu(1));
    Test.assertEqual(state.getModeMenuIndex(), 1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_MODE);
    Test.assert(!state.isModeMenuOpen());
    Test.assertEqual(state.getMode(), StationHopMode.HOP);
    Test.assertEqual(state.getHopSetting(), StationHopMode.AUTO);
    state.openModeMenu();
    Test.assertEqual(state.getModeMenuIndex(), 1);
    state.moveModeMenu(1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_MODE);
    Test.assertEqual(state.getHopSetting(), StationHopMode.CONFIRM);
    state.openModeMenu();
    state.moveModeMenu(1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_MODE);
    Test.assertEqual(state.getHopSetting(), StationHopMode.STOP);
    state.openModeMenu();
    state.moveModeMenu(1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_TOGGLE_RECORDING);
    state.openModeMenu();
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_EXIT_SAVE);
    state.openModeMenu();
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_EXIT_DISCARD);
    state.openModeMenu();
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    state.moveModeMenu(1);
    Test.assertEqual(state.getModeMenuIndex(), 0);
    Test.assertEqual(state.selectModeMenu(), StationHopMenu.ACTION_MODE);
    Test.assertEqual(state.getMode(), StationHopMode.FREE);
    state.openModeMenu();
    state.moveModeMenu(-1);
    Test.assertEqual(state.getModeMenuIndex(), 6);
    return true;
}

(:test)
function testHopModeSwitchResetsSession(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assertEqual(state.getVisitedCount(), 1);
    state.setMode(StationHopMode.FREE, StationHopMode.AUTO);
    Test.assertEqual(state.getVisitedCount(), 0);
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    Test.assertEqual(state.getCandidates().size(), 10);
    return true;
}

(:test)
function testHopArrivalNoticeExpires(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    Test.assert(state.isArrivalNotice());
    var next = state.getTarget() as Dictionary;
    var nextLat = (next[:lat] as Number) / 100000.0;
    var nextLon = (next[:lon] as Number) / 100000.0;
    state.updateFix(nextLat, nextLon, 0.0, true, 1005);
    Test.assert(state.isArrivalNotice());
    state.updateFix(nextLat, nextLon, 0.0, true, 1006);
    Test.assert(!state.isArrivalNotice());
    return true;
}

(:test)
function testHopNextWithinMaxDistance(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    var target = state.getTarget() as Dictionary;
    var targetLat = (target[:lat] as Number) / 100000.0;
    var targetLon = (target[:lon] as Number) / 100000.0;
    state.updateFix(targetLat, targetLon, 0.0, true, 1001);
    state.updateFix(targetLat, targetLon, 0.0, true, 1002);
    state.updateFix(targetLat, targetLon, 0.0, true, 1003);
    var next = state.getTarget() as Dictionary;
    var nextLat = (next[:lat] as Number) / 100000.0;
    var nextLon = (next[:lon] as Number) / 100000.0;
    Test.assert(Geo.distanceMeters(targetLat, targetLon, nextLat, nextLon) <= 5000.0);
    return true;
}

(:test)
function testHopConfirmRequiresArrival(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.CONFIRM);
    Test.assert(state.selectCurrent());
    Test.assert(!state.confirmNext());
    Test.assert(!state.declineNext());
    return true;
}

(:test)
function testHopSkipTarget(logger as Test.Logger) as Boolean {
    var state = new StationHopState();
    state.updateFix(35.681236, 139.767125, 0.0, true, 1000);
    state.setMode(StationHopMode.HOP, StationHopMode.AUTO);
    Test.assert(state.selectCurrent());
    Test.assert(state.skipTarget());
    Test.assert(!state.isNavigating());
    Test.assert(state.getTarget() == null);
    Test.assertEqual(state.getVisitedCount(), 0);
    Test.assert(state.getCandidates().size() > 0);
    return true;
}

