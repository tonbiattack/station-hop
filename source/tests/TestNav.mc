import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Test;

(:test)
function testBearingCardinal(logger as Test.Logger) as Boolean {
    var north = Nav.bearingDegrees(0.0, 0.0, 1.0, 0.0);
    Test.assert(north > 359.9 || north < 0.1);
    var east = Nav.bearingDegrees(0.0, 0.0, 0.0, 1.0);
    Test.assert(east > 89.9 && east < 90.1);
    var south = Nav.bearingDegrees(0.0, 0.0, -1.0, 0.0);
    Test.assert(south > 179.9 && south < 180.1);
    var west = Nav.bearingDegrees(0.0, 0.0, 0.0, -1.0);
    Test.assert(west > 269.9 && west < 270.1);
    return true;
}

(:test)
function testBearingWrap(logger as Test.Logger) as Boolean {
    var nw = Nav.bearingDegrees(0.0, 0.0, 0.1, -0.1);
    Test.assert(nw > 314.0 && nw < 316.0);
    var ne = Nav.bearingDegrees(0.0, 0.0, 0.1, 0.1);
    Test.assert(ne > 44.0 && ne < 46.0);

    var rel = Nav.relativeAngleRadians(0.0, 359.0 * Math.PI / 180.0);
    Test.assert(rel > 0.0 && rel < 0.02);
    var rel2 = Nav.relativeAngleRadians(359.0 * Math.PI / 180.0, 1.0 * Math.PI / 180.0);
    Test.assert(rel2 < 0.0 && rel2 > -0.04);
    return true;
}

(:test)
function testSameCoordinate(logger as Test.Logger) as Boolean {
    var d = Geo.distanceMeters(35.0, 139.0, 35.0, 139.0);
    Test.assert(d < 0.001);
    var b = Nav.bearingRadians(35.0, 139.0, 35.0, 139.0);
    Test.assert(b >= 0.0 && b < 2.0 * Math.PI);
    return true;
}

(:test)
function testDateline(logger as Test.Logger) as Boolean {
    var d = Geo.distanceMeters(0.0, 179.9, 0.0, -179.9);
    Test.assert(d > 22200.0 && d < 22300.0);
    var b = Nav.bearingDegrees(0.0, 179.9, 0.0, -179.9);
    Test.assert(b > 89.0 && b < 91.0);
    return true;
}

(:test)
function testRelativeDirections(logger as Test.Logger) as Boolean {
    var north = 0.0;
    var east = Math.PI / 2.0;
    var south = Math.PI;
    var west = 3.0 * Math.PI / 2.0;
    Test.assertEqual(Nav.directionFor(Nav.relativeAngleRadians(north, north)), Nav.DIRECTION_FRONT);
    Test.assertEqual(Nav.directionFor(Nav.relativeAngleRadians(north, east)), Nav.DIRECTION_LEFT);
    Test.assertEqual(Nav.directionFor(Nav.relativeAngleRadians(north, west)), Nav.DIRECTION_RIGHT);
    Test.assertEqual(Nav.directionFor(Nav.relativeAngleRadians(north, south)), Nav.DIRECTION_BACK);
    return true;
}

(:test)
function testDirectionBoundaries(logger as Test.Logger) as Boolean {
    var q = Math.PI / 4.0;
    Test.assertEqual(Nav.directionFor(q - 0.01), Nav.DIRECTION_FRONT);
    Test.assertEqual(Nav.directionFor(q + 0.01), Nav.DIRECTION_RIGHT);
    Test.assertEqual(Nav.directionFor(3.0 * q - 0.01), Nav.DIRECTION_RIGHT);
    Test.assertEqual(Nav.directionFor(3.0 * q + 0.01), Nav.DIRECTION_BACK);
    Test.assertEqual(Nav.directionFor(-q - 0.01), Nav.DIRECTION_LEFT);
    Test.assertEqual(Nav.directionFor(-3.0 * q - 0.01), Nav.DIRECTION_BACK);
    Test.assertEqual(Nav.directionFor(-3.0 * q + 0.01), Nav.DIRECTION_LEFT);
    return true;
}

(:test)
function testFormatDistance(logger as Test.Logger) as Boolean {
    Test.assertEqual(Nav.formatDistance(0.0), "0 m");
    Test.assertEqual(Nav.formatDistance(123.4), "123 m");
    Test.assertEqual(Nav.formatDistance(999.4), "999 m");
    Test.assertEqual(Nav.formatDistance(999.6), "1.0 km");
    Test.assertEqual(Nav.formatDistance(1000.0), "1.0 km");
    Test.assertEqual(Nav.formatDistance(1800.0), "1.8 km");
    Test.assertEqual(Nav.formatDistance(12345.0), "12.3 km");
    return true;
}

(:test)
function testFixValidity(logger as Test.Logger) as Boolean {
    var now = 1000;
    var valid = Nav.fixState(true, Position.QUALITY_GOOD, 995, now, 10);
    Test.assert(valid[:valid] as Boolean);
    Test.assertEqual(valid[:reason], "ok");

    var stale = Nav.fixState(true, Position.QUALITY_GOOD, 980, now, 10);
    Test.assert(!(stale[:valid] as Boolean));
    Test.assertEqual(stale[:reason], "stale");

    var poor = Nav.fixState(true, Position.QUALITY_POOR, 999, now, 10);
    Test.assert(!(poor[:valid] as Boolean));
    Test.assertEqual(poor[:reason], "low_quality");

    var lastKnown = Nav.fixState(true, Position.QUALITY_LAST_KNOWN, 999, now, 10);
    Test.assert(!(lastKnown[:valid] as Boolean));

    var noPos = Nav.fixState(false, Position.QUALITY_GOOD, 999, now, 10);
    Test.assert(!(noPos[:valid] as Boolean));
    Test.assertEqual(noPos[:reason], "no_position");

    var noTime = Nav.fixState(true, Position.QUALITY_GOOD, null, now, 10);
    Test.assert(!(noTime[:valid] as Boolean));
    Test.assertEqual(noTime[:reason], "no_time");

    var future = Nav.fixState(true, Position.QUALITY_GOOD, 1005, now, 10);
    Test.assert(future[:valid] as Boolean);
    Test.assertEqual(future[:ageSeconds], 0);
    return true;
}

(:test)
function testRelativeDirectionNoHeading(logger as Test.Logger) as Boolean {
    var result = Nav.computeRelative(35.0, 139.0, null, 35.0, 139.1);
    Test.assert(!(result[:hasHeading] as Boolean));
    Test.assert(result[:direction] == null);
    Test.assert((result[:distance] as Float) > 0.0);
    return true;
}

(:test)
function testRelativeDirectionWithHeading(logger as Test.Logger) as Boolean {
    var result = Nav.computeRelative(0.0, 0.0, 0.0, 0.0, 1.0);
    Test.assert(result[:hasHeading] as Boolean);
    Test.assertEqual(result[:direction], Nav.DIRECTION_RIGHT);
    return true;
}

(:test)
function testIsValidFixNull(logger as Test.Logger) as Boolean {
    Test.assert(!Nav.isValidFix(null, 1000, 10));
    return true;
}
