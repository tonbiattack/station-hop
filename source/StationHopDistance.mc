import Toybox.Lang;

module StationHopDistance {
    const ALL = "all";
    const UNDER_1KM = "under1";
    const FROM_1_TO_3KM = "1to3";
    const FROM_3_TO_5KM = "3to5";
    const OVER_5KM = "over5";
    const SIZE = 5;

    function label(band as String) as String {
        if (band.equals(UNDER_1KM)) {
            return "1km未満";
        }
        if (band.equals(FROM_1_TO_3KM)) {
            return "1〜3km";
        }
        if (band.equals(FROM_3_TO_5KM)) {
            return "3〜5km";
        }
        if (band.equals(OVER_5KM)) {
            return "5km以上";
        }
        return "すべて";
    }

    function minMeters(band as String) as Float {
        if (band.equals(FROM_1_TO_3KM)) {
            return 1000.0;
        }
        if (band.equals(FROM_3_TO_5KM)) {
            return 3000.0;
        }
        if (band.equals(OVER_5KM)) {
            return 5000.0;
        }
        return 0.0;
    }

    // Returns null when the band has no upper bound of its own.
    function maxMeters(band as String) as Float? {
        if (band.equals(UNDER_1KM)) {
            return 1000.0;
        }
        if (band.equals(FROM_1_TO_3KM)) {
            return 3000.0;
        }
        if (band.equals(FROM_3_TO_5KM)) {
            return 5000.0;
        }
        return null;
    }

    function matches(distance as Float, band as String) as Boolean {
        if (band.equals(ALL)) {
            return true;
        }
        if (band.equals(UNDER_1KM)) {
            return distance < 1000.0;
        }
        if (band.equals(FROM_1_TO_3KM)) {
            return distance >= 1000.0 && distance < 3000.0;
        }
        if (band.equals(FROM_3_TO_5KM)) {
            return distance >= 3000.0 && distance < 5000.0;
        }
        if (band.equals(OVER_5KM)) {
            return distance >= 5000.0;
        }
        return true;
    }

    function indexOf(band as String) as Number {
        if (band.equals(UNDER_1KM)) {
            return 1;
        }
        if (band.equals(FROM_1_TO_3KM)) {
            return 2;
        }
        if (band.equals(FROM_3_TO_5KM)) {
            return 3;
        }
        if (band.equals(OVER_5KM)) {
            return 4;
        }
        return 0;
    }

    function bandAt(index as Number) as String {
        if (index == 1) {
            return UNDER_1KM;
        }
        if (index == 2) {
            return FROM_1_TO_3KM;
        }
        if (index == 3) {
            return FROM_3_TO_5KM;
        }
        if (index == 4) {
            return OVER_5KM;
        }
        return ALL;
    }
}
