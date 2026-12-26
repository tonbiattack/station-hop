import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
function testGeoDistance(logger as Test.Logger) as Boolean {
    var same = Geo.distanceMeters(35.681236, 139.767125, 35.681236, 139.767125);
    Test.assert(same < 0.001);

    var equator = Geo.distanceMeters(0.0, 0.0, 0.0, 1.0);
    Test.assert(equator > 111190.0 && equator < 111200.0);

    var tokyoOsaka = Geo.distanceMeters(35.681236, 139.767125, 34.702485, 135.495951);
    Test.assert(tokyoOsaka > 403000.0 && tokyoOsaka < 403100.0);
    return true;
}

(:test)
function testStationSearchOneNearest(logger as Test.Logger) as Boolean {
    var lat = (StationData.LATS[0] as Number) / 100000.0;
    var lon = (StationData.LONS[0] as Number) / 100000.0;
    StationSearchOne.queryLat = lat;
    StationSearchOne.queryLon = lon;
    StationSearchOne.queryMaxDistance = 5000.0;
    StationSearchOne.queryMinDistance = null;
    var result = StationSearchOne.nearestOne();
    Test.assert(result != null);
    Test.assertEqual(result[:index], 0);
    return true;
}

(:test)
function testNearestTieBreak(logger as Test.Logger) as Boolean {
    var ids = [2, 1];
    var lats = [0, 0];
    var lons = [100, -100];
    var names = ["B", "A"];
    var lines = ["", ""];
    var result = StationSearch.nearestFromArrays(ids, lats, lons, names, lines, 0.0, 0.0, 2, null, null);
    Test.assertEqual(result.size(), 2);
    Test.assertEqual(result[0][:id], 1);
    Test.assertEqual(result[1][:id], 2);

    var limited = StationSearch.nearestFromArrays(ids, lats, lons, names, lines, 0.0, 0.0, 1, null, null);
    Test.assertEqual(limited.size(), 1);
    Test.assertEqual(limited[0][:id], 1);
    return true;
}

(:test)
function testNearestMaxDistance(logger as Test.Logger) as Boolean {
    var ids = [1, 2];
    var lats = [0, 0];
    var lons = [100, 1000];
    var names = ["near", "far"];
    var lines = ["", ""];
    var result = StationSearch.nearestFromArrays(ids, lats, lons, names, lines, 0.0, 0.0, 10, 500.0, null);
    Test.assertEqual(result.size(), 1);
    Test.assertEqual(result[0][:id], 1);
    return true;
}

(:test)
function testNearestEmpty(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearestFromArrays([], [], [], [], [], 35.0, 139.0, 10, null, null);
    Test.assertEqual(result.size(), 0);
    return true;
}

(:test)
function testNearestDense(logger as Test.Logger) as Boolean {
    var ids = [];
    var lats = [];
    var lons = [];
    var names = [];
    var lines = [];
    for (var i = 0; i < 100; i++) {
        ids.add(100 - i);
        lats.add(3568000);
        lons.add(13976700);
        names.add("S");
        lines.add("");
    }
    var result = StationSearch.nearestFromArrays(ids, lats, lons, names, lines, 35.68, 139.767, 10, null, null);
    Test.assertEqual(result.size(), 10);
    Test.assertEqual(result[0][:id], 1);
    Test.assertEqual(result[9][:id], 10);
    return true;
}

(:test)
function testRealDataTokyo(logger as Test.Logger) as Boolean {
    Test.assert(StationData.COUNT > 3000);
    var result = StationSearch.nearest(35.681236, 139.767125, 10, null, null);
    Test.assertEqual(result.size(), 10);
    Test.assertEqual(result[0][:name], "東京");
    Test.assert((result[0][:distance] as Float) < 100.0);
    for (var i = 0; i < result.size() - 1; i++) {
        var a = result[i][:distance] as Float;
        var b = result[i + 1][:distance] as Float;
        Test.assert(a <= b + 0.0001);
    }
    return true;
}

(:test)
function testRealDataOutOfRange(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearest(0.0, 0.0, 10, 1000.0, null);
    Test.assertEqual(result.size(), 0);
    return true;
}

(:test)
function testRealDataMaxDistance(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearest(35.681236, 139.767125, 10, 500.0, null);
    Test.assert(result.size() > 0);
    for (var i = 0; i < result.size(); i++) {
        Test.assert((result[i][:distance] as Float) <= 500.0);
    }
    return true;
}

(:test)
function testRealDataLimit(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearest(35.681236, 139.767125, 3, null, null);
    Test.assertEqual(result.size(), 3);
    return true;
}

(:test)
function testRealDataFarOutside(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearest(10.0, 10.0, 10, 50000.0, null);
    Test.assertEqual(result.size(), 0);
    var unlimited = StationSearch.nearest(10.0, 10.0, 10, null, null);
    Test.assertEqual(unlimited.size(), 0);
    return true;
}

(:test)
function testNearestSameNameDifferentStations(logger as Test.Logger) as Boolean {
    var ids = [1, 2];
    var lats = [3568000, 3568000];
    var lons = [13976700, 13977000];
    var names = ["同名", "同名"];
    var lines = ["A", "B"];
    var result = StationSearch.nearestFromArrays(ids, lats, lons, names, lines, 35.68, 139.767, 10, null, null);
    Test.assertEqual(result.size(), 2);
    Test.assertEqual(result[0][:id], 1);
    Test.assertEqual(result[1][:id], 2);
    Test.assertEqual(result[0][:name], "同名");
    Test.assertEqual(result[1][:name], "同名");
    return true;
}

(:test)
function testNearestOneRealData(logger as Test.Logger) as Boolean {
    var result = StationSearch.nearestOne(35.681236, 139.767125, 5000.0, null);
    Test.assert(result != null);
    Test.assertEqual(result[:name], "東京");
    Test.assert((result[:distance] as Float) < 100.0);

    var none = StationSearch.nearestOne(0.0, 0.0, 1000.0, null);
    Test.assert(none == null);
    return true;
}

(:test)
function testMemoryStats(logger as Test.Logger) as Boolean {
    var stats = System.getSystemStats();
    logger.debug(
        "memory used=" + stats.usedMemory +
        " total=" + stats.totalMemory +
        " free=" + stats.freeMemory
    );
    return true;
}
