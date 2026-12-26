import Toybox.Lang;
import Toybox.Test;

(:test)
function testCollectionEmpty(logger as Test.Logger) as Boolean {
    var history = new StationHopHistory(false, false);
    var stats = StationHopCollection.stats(history);
    Test.assertEqual(stats[:visited], 0);
    Test.assertEqual(stats[:total], StationData.COUNT);
    Test.assertEqual(stats[:unvisited], StationData.COUNT);
    Test.assertEqual(stats[:percentText], "0.0%");
    var regions = stats[:regions] as Array;
    Test.assertEqual(regions.size(), StationData.REGION_COUNT);
    var sum = 0;
    for (var i = 0; i < regions.size(); i++) {
        var region = regions[i] as Dictionary;
        Test.assertEqual(region[:visited], 0);
        Test.assertEqual(region[:unvisited], region[:total]);
        Test.assertEqual(region[:percentText], "0.0%");
        sum += region[:total] as Number;
    }
    Test.assertEqual(sum, StationData.COUNT);
    return true;
}

(:test)
function testCollectionVisitedAndRegions(logger as Test.Logger) as Boolean {
    var history = new StationHopHistory(false, false);
    Test.assert(history.markVisited(3766));
    Test.assert(history.markVisited(7068));
    Test.assert(!history.markVisited(3766));
    var stats = StationHopCollection.stats(history);
    Test.assertEqual(stats[:visited], 2);
    Test.assertEqual(stats[:unvisited], StationData.COUNT - 2);
    var regions = stats[:regions] as Array;
    var kanto = regions[0] as Dictionary;
    var kansai = regions[1] as Dictionary;
    Test.assertEqual(kanto[:name], "首都圏");
    Test.assertEqual(kansai[:name], "関西");
    Test.assertEqual(kanto[:visited], 1);
    Test.assertEqual(kansai[:visited], 1);
    Test.assertEqual(kanto[:unvisited], (kanto[:total] as Number) - 1);
    Test.assertEqual(kansai[:unvisited], (kansai[:total] as Number) - 1);
    return true;
}

(:test)
function testCollectionPercentFormat(logger as Test.Logger) as Boolean {
    Test.assertEqual(StationHopCollection.formatPercent(0, 0), "0.0%");
    Test.assertEqual(StationHopCollection.formatPercent(0, 3973), "0.0%");
    Test.assertEqual(StationHopCollection.formatPercent(1, 3), "33.3%");
    Test.assertEqual(StationHopCollection.formatPercent(2, 3), "66.6%");
    Test.assertEqual(StationHopCollection.formatPercent(3973, 3973), "100.0%");
    return true;
}

(:test)
function testCollectionIndexLookup(logger as Test.Logger) as Boolean {
    Test.assert(StationHopCollection.indexOfId(3766) >= 0);
    Test.assert(StationHopCollection.indexOfId(7068) >= 0);
    Test.assertEqual(StationHopCollection.indexOfId(999999999), -1);
    return true;
}

(:test)
function testCollectionScreenState(logger as Test.Logger) as Boolean {
    var state = new StationHopState(new StationHopHistory(false, false));
    Test.assert(!state.isCollectionOpen());
    state.openCollection();
    Test.assert(state.isCollectionOpen());
    Test.assert(!state.isModeMenuOpen());
    Test.assert(state.moveCollection(1));
    Test.assertEqual(state.getCollectionScroll(), 0);
    var stats = state.getCollectionStats();
    Test.assertEqual(stats[:visited], 0);
    state.closeCollection();
    Test.assert(!state.isCollectionOpen());
    return true;
}
