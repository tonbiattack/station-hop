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
