import Toybox.Lang;

// Read-only collection statistics derived from the persisted visited history.
// The denominator is always the station count shipped in StationData, so the
// percentage is "visited / stations in this build", not a national total.
module StationHopCollection {
    function stats(history as StationHopHistory) as Dictionary {
        var total = StationData.COUNT;
        var regionVisited = [];
        for (var r = 0; r < StationData.REGION_COUNT; r++) {
            regionVisited.add(0);
        }
        var visited = 0;
        var ids = history.getVisitedIds();
        for (var i = 0; i < ids.size(); i++) {
            var id = ids[i] as Number;
            var index = indexOfId(id);
            if (index < 0) {
                continue;
            }
            visited++;
            var region = StationData.REGION_IDS[index] as Number;
            if (region >= 0 && region < regionVisited.size()) {
                regionVisited[region] = (regionVisited[region] as Number) + 1;
            }
        }
        var regions = [];
        for (var r = 0; r < StationData.REGION_COUNT; r++) {
            var regionTotal = StationData.REGION_COUNTS[r] as Number;
            var regionCount = regionVisited[r] as Number;
            regions.add({
                :name => StationData.REGION_NAMES[r] as String,
                :visited => regionCount,
                :total => regionTotal,
                :unvisited => regionTotal - regionCount,
                :percentText => formatPercent(regionCount, regionTotal)
            });
        }
        return {
            :total => total,
            :visited => visited,
            :unvisited => total - visited,
            :percentText => formatPercent(visited, total),
            :regions => regions
        };
    }

    function formatPercent(visited as Number, total as Number) as String {
        if (total <= 0) {
            return "0.0%";
        }
        var permille = (visited * 1000) / total;
        return (permille / 10).toString() + "." + (permille % 10).toString() + "%";
    }

    function indexOfId(id as Number) as Number {
        var lo = 0;
        var hi = StationData.IDS.size() - 1;
        while (lo <= hi) {
            var mid = (lo + hi) / 2;
            var value = StationData.IDS[mid] as Number;
            if (value == id) {
                return mid;
            }
            if (value < id) {
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return -1;
    }
}
