import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class StationHopView extends WatchUi.View {
    private var _state as StationHopState;
    private var _recorder as StationHopRecorder;
    private var _timer as Timer.Timer?;
    private var _historyNoticeUntil as Number = 0;

    function initialize(state as StationHopState, recorder as StationHopRecorder) {
        View.initialize();
        _state = state;
        _recorder = recorder;
    }

    function onShow() as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
            _timer.start(method(:onTick), 1000, true);
        }
    }

    function onHide() as Void {
        if (_timer != null) {
            _timer.stop();
            _timer = null;
        }
    }

    function onTick() as Void {
        _state.update(Position.getInfo(), Time.now().value());
        if (_state.getHistory().consumeResetNotice()) {
            _historyNoticeUntil = Time.now().value() + 5;
        }
        if (_state.consumeArrivalEvent()) {
            vibrate();
        }
        WatchUi.requestUpdate();
    }

    function setPosition(info as Position.Info) as Void {
        _state.update(info, Time.now().value());
        if (_state.getHistory().consumeResetNotice()) {
            _historyNoticeUntil = Time.now().value() + 5;
        }
        if (_state.consumeArrivalEvent()) {
            vibrate();
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (_state.isCollectionOpen()) {
            drawCollection(dc);
            return;
        }
        if (_state.isDistanceMenuOpen()) {
            drawDistanceMenu(dc);
            return;
        }
        if (_state.isModeMenuOpen()) {
            drawModeMenu(dc);
            return;
        }
        if (_state.isNavigating()) {
            if (_state.isArrived()) {
                drawArrival(dc);
            } else {
                drawNavigation(dc);
            }
            return;
        }
        if (_state.isHopFinished()) {
            drawHopFinished(dc);
            return;
        }
        drawCandidates(dc);
    }

    private function drawCandidates(dc as Dc) as Void {
        var w = dc.getWidth();
        dc.drawText(w / 2, 10, Graphics.FONT_XTINY, "Station Hop", Graphics.TEXT_JUSTIFY_CENTER);
        if (_recorder.isRecording()) {
            dc.drawText(w - 60, 58, Graphics.FONT_XTINY, "REC", Graphics.TEXT_JUSTIFY_RIGHT);
        } else if (_recorder.hasSession()) {
            dc.drawText(w - 60, 58, Graphics.FONT_XTINY, "PAUSE", Graphics.TEXT_JUSTIFY_RIGHT);
        }
        var modeLabel = "自由探索";
        if (_state.getMode().equals(StationHopMode.HOP)) {
            modeLabel = "駅めぐり";
        }
        if (Time.now().value() < _historyNoticeUntil) {
            dc.drawText(w / 2, 34, Graphics.FONT_XTINY, "履歴を初期化", Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.drawText(w / 2, 34, Graphics.FONT_XTINY, modeLabel, Graphics.TEXT_JUSTIFY_CENTER);
        }
        if (!_state.hasFix()) {
            dc.drawText(w / 2, 80, Graphics.FONT_SMALL, "GPS待機", Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 110, Graphics.FONT_XTINY, "位置情報を取得中", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var candidates = _state.getCandidates();
        if (candidates.size() == 0) {
            if (_state.isBandEmpty()) {
                dc.drawText(w / 2, 80, Graphics.FONT_SMALL, "距離帯に候補なし", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(w / 2, 110, Graphics.FONT_XTINY, "BACK で距離帯変更", Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                dc.drawText(w / 2, 80, Graphics.FONT_SMALL, "データ範囲外", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(w / 2, 110, Graphics.FONT_XTINY, "対応地域外です", Graphics.TEXT_JUSTIFY_CENTER);
            }
            return;
        }
        var header = "近くの駅";
        if (!_state.getDistanceBand().equals(StationHopDistance.ALL)) {
            header = "近くの駅 " + StationHopDistance.label(_state.getDistanceBand());
        }
        if (_state.isUnvisitedOnly()) {
            header = header + " 未訪問";
        }
        dc.drawText(w / 2, 62, Graphics.FONT_XTINY, header, Graphics.TEXT_JUSTIFY_CENTER);
        var selected = _state.getSelectedIndex();
        var rowHeight = 23;
        var startY = 90;
        for (var i = 0; i < candidates.size(); i++) {
            var y = startY + i * rowHeight;
            var c = candidates[i] as Dictionary;
            var rel = _state.getCandidateRelative(i);
            var name = c[:name] as String;
            var line = c[:line] as String;
            if (hasDuplicateName(candidates, i) && line.length() > 0) {
                name = name + " (" + line + ")";
            }
            if (_state.isVisited(c[:id] as Number)) {
                name = "済 " + name;
            }
            var label = fitText(dc, name, Graphics.FONT_XTINY, 170);
            if (i == selected) {
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawRectangle(18, y - 2, 354, 22);
                dc.drawText(26, y, Graphics.FONT_XTINY, ">", Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.drawText(40, y, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT);
            var dir = "?";
            var dist = "--";
            if (rel != null) {
                dir = directionLabel(rel[:direction] as Number?);
                dist = Nav.formatDistance(rel[:distance] as Float);
            }
            dc.drawText(250, y, Graphics.FONT_XTINY, dir, Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(360, y, Graphics.FONT_XTINY, dist, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "UP/DOWN 選択 START", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK モード", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawNavigation(dc as Dc) as Void {
        var w = dc.getWidth();
        var target = _state.getTarget();
        if (target == null) {
            dc.drawText(w / 2, 150, Graphics.FONT_SMALL, "GPS待機", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var name = target[:name] as String;
        var line = target[:line] as String;
        dc.drawText(
            w / 2,
            30,
            Graphics.FONT_SMALL,
            fitText(dc, name, Graphics.FONT_SMALL, 300),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        if (line.length() > 0) {
            dc.drawText(
                w / 2,
                72,
                Graphics.FONT_XTINY,
                fitText(dc, line, Graphics.FONT_XTINY, 300),
                Graphics.TEXT_JUSTIFY_CENTER
            );
        }
        if (_state.isArrivalNotice()) {
            dc.drawText(w / 2, 100, Graphics.FONT_SMALL, "到着", Graphics.TEXT_JUSTIFY_CENTER);
        } else if (_state.getMode().equals(StationHopMode.HOP)) {
            dc.drawText(
                w / 2,
                100,
                Graphics.FONT_XTINY,
                Lang.format("訪問 $1$ 駅", [_state.getVisitedCount()]),
                Graphics.TEXT_JUSTIFY_CENTER
            );
        }
        if (!_state.hasFix()) {
            dc.drawText(w / 2, 150, Graphics.FONT_MEDIUM, "GPS待機", Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 200, Graphics.FONT_XTINY, "位置情報を取得中", Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 候補", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var rel = _state.getTargetRelative();
        if (rel == null) {
            dc.drawText(w / 2, 150, Graphics.FONT_SMALL, "GPS待機", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        if (rel[:hasHeading] as Boolean) {
            drawArrow(dc, rel[:direction] as Number);
        } else {
            dc.drawText(w / 2, 150, Graphics.FONT_SMALL, "方向取得中", Graphics.TEXT_JUSTIFY_CENTER);
        }
        var dist = Nav.formatDistance(rel[:distance] as Float);
        dc.drawText(w / 2, 300, Graphics.FONT_MEDIUM, dist, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 候補", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawArrival(dc as Dc) as Void {
        var w = dc.getWidth();
        var target = _state.getTarget();
        if (target == null) {
            dc.drawText(w / 2, 150, Graphics.FONT_SMALL, "到着", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var name = target[:name] as String;
        dc.drawText(w / 2, 30, Graphics.FONT_SMALL, "到着", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(
            w / 2,
            60,
            Graphics.FONT_SMALL,
            fitText(dc, name, Graphics.FONT_SMALL, 300),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        if (_state.getHopSetting().equals(StationHopMode.CONFIRM)) {
            var next = _state.getPendingNext();
            if (next != null) {
                var nextStation = next as Dictionary;
                var nextName = nextStation[:name] as String;
                dc.drawText(w / 2, 110, Graphics.FONT_XTINY, "次の駅", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(
                    w / 2,
                    135,
                    Graphics.FONT_SMALL,
                    fitText(dc, nextName, Graphics.FONT_SMALL, 300),
                    Graphics.TEXT_JUSTIFY_CENTER
                );
                dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "START 次へ", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 候補", Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                dc.drawText(w / 2, 130, Graphics.FONT_XTINY, "近くに未訪問駅なし", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "START 終了", Graphics.TEXT_JUSTIFY_CENTER);
                dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 候補", Graphics.TEXT_JUSTIFY_CENTER);
            }
            return;
        }
        dc.drawText(
            w / 2,
            130,
            Graphics.FONT_SMALL,
            Lang.format("訪問 $1$ 駅", [_state.getVisitedCount()]),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "START 候補", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 終了", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawHopFinished(dc as Dc) as Void {
        var w = dc.getWidth();
        dc.drawText(w / 2, 60, Graphics.FONT_SMALL, "駅めぐり完了", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(
            w / 2,
            110,
            Graphics.FONT_MEDIUM,
            Lang.format("訪問 $1$ 駅", [_state.getVisitedCount()]),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        if (_state.isBandEmpty()) {
            dc.drawText(w / 2, 160, Graphics.FONT_XTINY, "距離帯に候補なし", Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "START 自由探索", Graphics.TEXT_JUSTIFY_CENTER);
            dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK モード", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        dc.drawText(w / 2, 160, Graphics.FONT_XTINY, "近くに未訪問駅なし", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 325, Graphics.FONT_XTINY, "START 自由探索", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 350, Graphics.FONT_XTINY, "BACK 終了", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawCollection(dc as Dc) as Void {
        var w = dc.getWidth();
        var stats = _state.getCollectionStats();
        dc.drawText(w / 2, 30, Graphics.FONT_SMALL, "コレクション", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(
            w / 2,
            80,
            Graphics.FONT_XTINY,
            Lang.format("訪問 $1$ / $2$ 駅", [stats[:visited], stats[:total]]),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        dc.drawText(
            w / 2,
            110,
            Graphics.FONT_XTINY,
            Lang.format("未訪問 $1$ 駅", [stats[:unvisited]]),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        dc.drawText(
            w / 2,
            140,
            Graphics.FONT_SMALL,
            "達成率 " + (stats[:percentText] as String),
            Graphics.TEXT_JUSTIFY_CENTER
        );
        var regions = stats[:regions] as Array;
        var scroll = _state.getCollectionScroll();
        for (var i = 0; i < 2 && scroll + i < regions.size(); i++) {
            var region = regions[scroll + i] as Dictionary;
            var y = 200 + i * 60;
            dc.drawText(
                w / 2,
                y,
                Graphics.FONT_XTINY,
                region[:name] as String,
                Graphics.TEXT_JUSTIFY_CENTER
            );
            dc.drawText(
                w / 2,
                y + 24,
                Graphics.FONT_XTINY,
                Lang.format(
                    "$1$ / $2$ ($3$)",
                    [region[:visited], region[:total], region[:percentText]]
                ),
                Graphics.TEXT_JUSTIFY_CENTER
            );
        }
        dc.drawText(w / 2, 340, Graphics.FONT_XTINY, "UP/DOWN スクロール", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 365, Graphics.FONT_XTINY, "BACK 戻る", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawDistanceMenu(dc as Dc) as Void {
        var w = dc.getWidth();
        dc.drawText(w / 2, 30, Graphics.FONT_SMALL, "距離帯", Graphics.TEXT_JUSTIFY_CENTER);
        var selected = _state.getDistanceMenuIndex();
        for (var i = 0; i < StationHopDistance.SIZE; i++) {
            var y = 70 + i * 34;
            if (i == selected) {
                dc.drawRectangle(40, y - 2, 310, 28);
                dc.drawText(50, y, Graphics.FONT_XTINY, ">", Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.drawText(
                w / 2,
                y,
                Graphics.FONT_XTINY,
                StationHopDistance.label(StationHopDistance.bandAt(i)),
                Graphics.TEXT_JUSTIFY_CENTER
            );
        }
        dc.drawText(w / 2, 320, Graphics.FONT_XTINY, "UP/DOWN START", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawModeMenu(dc as Dc) as Void {
        var w = dc.getWidth();
        var recordingLabel = "記録 開始";
        if (_recorder.isRecording()) {
            recordingLabel = "記録 一時停止";
        } else if (_recorder.hasSession()) {
            recordingLabel = "記録 再開";
        }
        var items = [
            "自由探索",
            "駅めぐり 自動",
            "駅めぐり 確認",
            "駅めぐり 停止",
            recordingLabel,
            "距離帯: " + StationHopDistance.label(_state.getDistanceBand()),
            "未訪問のみ: " + (_state.isUnvisitedOnly() ? "ON" : "OFF"),
            "コレクション",
            "履歴リセット",
            "記録を保存して終了",
            "記録を破棄して終了"
        ];
        dc.drawText(w / 2, 30, Graphics.FONT_SMALL, "モード", Graphics.TEXT_JUSTIFY_CENTER);
        var selected = _state.getModeMenuIndex();
        for (var i = 0; i < items.size(); i++) {
            var y = 56 + i * 24;
            if (i == selected) {
                dc.drawRectangle(40, y - 2, 310, 24);
                dc.drawText(50, y, Graphics.FONT_XTINY, ">", Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.drawText(w / 2, y, Graphics.FONT_XTINY, items[i] as String, Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.drawText(w / 2, 430, Graphics.FONT_XTINY, "UP/DOWN START", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawArrow(dc as Dc, direction as Number) as Void {
        var cx = dc.getWidth() / 2;
        var cy = 180;
        var len = 60;
        var head = 20;
        dc.setPenWidth(6);
        if (direction == Nav.DIRECTION_FRONT) {
            dc.drawLine(cx, cy + len, cx, cy - len);
            dc.drawLine(cx, cy - len, cx - head, cy - len + head);
            dc.drawLine(cx, cy - len, cx + head, cy - len + head);
        } else if (direction == Nav.DIRECTION_RIGHT) {
            dc.drawLine(cx - len, cy, cx + len, cy);
            dc.drawLine(cx + len, cy, cx + len - head, cy - head);
            dc.drawLine(cx + len, cy, cx + len - head, cy + head);
        } else if (direction == Nav.DIRECTION_BACK) {
            dc.drawLine(cx, cy - len, cx, cy + len);
            dc.drawLine(cx, cy + len, cx - head, cy + len - head);
            dc.drawLine(cx, cy + len, cx + head, cy + len - head);
        } else {
            dc.drawLine(cx + len, cy, cx - len, cy);
            dc.drawLine(cx - len, cy, cx - len + head, cy - head);
            dc.drawLine(cx - len, cy, cx - len + head, cy + head);
        }
        dc.setPenWidth(1);
    }

    private function directionLabel(direction as Number?) as String {
        if (direction == null) {
            return "?";
        }
        if (direction == Nav.DIRECTION_FRONT) {
            return "前";
        }
        if (direction == Nav.DIRECTION_RIGHT) {
            return "右";
        }
        if (direction == Nav.DIRECTION_BACK) {
            return "後";
        }
        return "左";
    }

    private function hasDuplicateName(candidates as Array, index as Number) as Boolean {
        var name = (candidates[index] as Dictionary)[:name];
        for (var i = 0; i < candidates.size(); i++) {
            if (i != index && ((candidates[i] as Dictionary)[:name] as String).equals(name as String)) {
                return true;
            }
        }
        return false;
    }

    private function fitText(dc as Dc, text as String, font as Graphics.FontType, maxWidth as Number) as String {
        if (dc.getTextWidthInPixels(text, font) <= maxWidth) {
            return text;
        }
        var s = text;
        while (s.length() > 1 && dc.getTextWidthInPixels(s + "...", font) > maxWidth) {
            s = s.substring(0, s.length() - 1) as String;
        }
        return s + "...";
    }

    private function vibrate() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(50, 200)]);
        }
    }
}
