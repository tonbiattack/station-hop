# 開発環境・検証メモ

対象機種: **Garmin Forerunner 165 Music (`fr165m`)**。Connect IQ SDK 9.3.0 / device API 5.2.0 で確認。

## アプリ種別の判断

- **Device App (`watch-app`) を採用**。物理ボタン (UP/DOWN/START/BACK) を直接扱え、独自の `ActivityRecording` を開始・保存・破棄できることをシミュレーターで確認した。
- Data Field は標準ラン画面との統合候補だが、ボタン入力を直接受け取れる前提にできないため MVP では採用しない。Issue #7 で最小プロトタイプを追加し、別途検証する。
- メモリ上限は SDK のデバイス定義 `%APPDATA%\Garmin\ConnectIQ\Devices\fr165m\compiler.json` の `appTypes[].memoryLimit` で確認できる。`fr165m` の値は次のとおり（公式 SDK 同梱のデバイス定義）。

| アプリ種別 | memoryLimit (bytes) | KB |
| --- | ---: | ---: |
| watchApp (Device App) | 786432 | 768 |
| datafield (Data Field) | 262144 | 256 |
| watchFace | 131072 | 128 |
| background | 65536 | 64 |
| glance | 65536 | 64 |
| audioContentProvider | 524288 | 512 |

- `monkeyc --build-stats 0` の `Data` は**データ格納サイズ**、シミュレーターのメモリ表示は**実行時RAM**であり、同じものではない。実機の実行時RAMは未計測。

## ビルド

```powershell
# 署名鍵（初回のみ。keys/ は .gitignore 済み。絶対にコミットしない）
& "C:\Program Files\Git\usr\bin\openssl.exe" genrsa -out keys/developer_key.pem 4096
& "C:\Program Files\Git\usr\bin\openssl.exe" pkcs8 -topk8 -inform PEM -outform DER -in keys/developer_key.pem -out keys/developer_key.der -nocrypt

# 通常ビルド
./scripts/build.ps1 -Device fr165m -Output bin/station-hop.prg

# テスト用ビルド
./scripts/build.ps1 -Device fr165m -Output bin/station-hop-test.prg -Test

# サイズ確認
./scripts/build.ps1 -Device fr165m -Output bin/station-hop.prg -Stats

# Data Field 版（Issue #7）
./scripts/build.ps1 -Device fr165m -Jungle monkey-datafield.jungle -Output bin/station-hop-field.prg -Stats
```

`scripts/build.ps1` は `CONNECTIQ_HOME` か `%APPDATA%\Garmin\ConnectIQ\Sdks\connectiq-sdk-*` の最新 SDK を自動で使う。

## 単体テスト

```powershell
./scripts/test.ps1 -Device fr165m
```

`monkeyc -t` でテスト用 PRG を作り、シミュレーター上で `monkeydo <prg> fr165m /t` を実行する。シミュレーターが起動していなければ `scripts/test.ps1` が起動する。テスト関数の戻り値型 `Boolean` を使うには `import Toybox.Lang;` が必要。

## 駅データの生成とテスト

```powershell
# 原本を data/raw/N02-24_GML.zip に置いて実行
python tools/station_pipeline.py `
  --input data/raw/N02-24_GML.zip `
  --output data/stations.json `
  --mc-output source/StationData.mc `
  --regions kanto,kansai `
  --downloaded 2026-12-26

# Python テスト（変換・統合・検索）
python -m unittest discover -s tests -v

# メモリ計測（シミュレーター）
./scripts/measure_memory.ps1 -Device fr165m -Sizes 100,500,1000,5000 -National
```

- 収録データは首都圏・関西の 3973 駅。出典・ライセンス・スキーマ・変換規則は `data/README.md` を参照。
- `data/raw/` と `data/measure/` はコミットしない。
- 全国データ（9033 駅）は計測用に生成できるが、アプリの既定ビルドには含めていない。

### メモリ計測結果（fr165m シミュレーター）

| データ | 駅数 | ビルド統計 Data (bytes) | watchApp 上限 786432 比 |
| --- | ---: | ---: | ---: |
| 収録データ（首都圏・関西） | 3973 | 164296 | 20.9% |
| 合成 100 | 100 | 16648 | 2.1% |
| 合成 500 | 500 | 33048 | 4.2% |
| 合成 1000 | 1000 | 53552 | 6.8% |
| 合成 5000 | 5000 | 221552 | 28.2% |
| 全国 N02（計測のみ） | 9033 | 350208 | 44.5% |

この表はビルド統計の `Data`（静的データ格納サイズ）であり、実行時RAMではない。シミュレーターの実行時メモリ表示は Device App で約498KB（上限763.6KB表示）、Data Field で252.5KB（上限表示）だった。実機の実行時RAM・起動時間・検索時間・電池消費は未検証。

## 標準ラン vs Device App 記録指標（Issue #1 追加検証、実機未確認）

Issue #1 に追加された「標準ランニングとの記録互換性」の検証は、実機 Forerunner 165 Music が必要なため未実施。以下は現時点の整理で、実機結果ではない。Connect IQ の `ActivityRecording` で記録できる範囲は SDK/API に依存し、標準ランの VO2max・トレーニング効果・リカバリータイム等をアプリから取得・記録する手段は今回確認していない。

| 指標 | 公式根拠（SDK/API） | 実機結果（標準ラン vs Device App） | 判定 |
| --- | --- | --- | --- |
| GPS軌跡 | `ActivityRecording` の FIT 記録 | 未実施 | 未確認 |
| 距離 | 同上 | 未実施 | 未確認 |
| ペース | 同上 | 未実施 | 未確認 |
| 心拍 | センサー利用時の FIT 記録。Connect IQ API からの取得可否は未確認 | 未実施 | 未確認 |
| ケイデンス | 同上 | 未実施 | 未確認 |
| 経過時間 | `ActivityRecording` の FIT 記録 | 未実施 | 未確認 |
| 自動/手動ラップ | 標準ラン側の機能。Device App にラップ操作は未実装 | 未実施 | 未確認 |
| Garmin Connect 同期 | FIT 保存はシミュレーターで成功。実機同期は未確認 | 未実施 | 未確認 |
| VO2max | 標準ラン側の指標。Connect IQ API での取得・記録は未確認 | 未実施 | 未確認 |
| トレーニング効果 | 同上 | 未実施 | 未確認 |
| リカバリータイム | 同上 | 未実施 | 未確認 |

判定は「同等 / 差異あり / 非対応 / 未確認」のいずれか。実機で短時間の比較を行い、更新されない指標は測定成立条件（時間・強度・センサー）も記録する。Device App で重要な運動記録が維持できない場合は、#7 の Data Field 方式と比較して MVP 方針を決める。

## Data Field レイアウト・採用判断（Issue #7）

| レイアウト | 状態 | 備考 |
| --- | --- | --- |
| 1分割 | 未確認 | シミュレーターでデータフィールド割当て未完了 |
| 2分割 | 未確認 | 同上 |
| 3分割 | 未確認 | 同上 |
| 4分割 | 未確認 | 同上 |

プロトタイプは `dc.getWidth()` / `dc.getHeight()` と `FONT_XTINY` で描画し、1/2/3/4分割での欠け・視認性は未確認。標準ラン記録との共存、直接ボタン入力の制約、Device App との同時稼働・共有ストレージを前提にしない設計は Issue #7 のとおり。採用/見送りは実機検証後に判断する（現時点は保留）。

## 実機検証手順（Issue #1/#2/#6/#7 追加分）

1. Forerunner 165 Music に `bin/station-hop.prg` と `bin/station-hop-field.prg` をインストールする。
2. 標準ランを GPS・心拍・ケイデンスありで10分以上実施し、保存して Garmin Connect に同期する。FIT/TCX をエクスポートし、GPS軌跡・距離・ペース・心拍・ケイデンス・経過時間・ラップ・VO2max・トレーニング効果・リカバリータイムを記録する。
3. 同じ条件で Device App の記録を開始し、10分以上実施して保存・同期する。同じ指標を記録し、表の判定を埋める。
4. 指標が更新されない場合は、実施時間・強度・センサー・GPS精度を記録し、「非対応」と断定せず「未確認」とする。
5. Data Field を標準ランのデータフィールド 1/2/3/4 に割り当て、各レイアウトで駅名・矢印・距離が欠けないか、標準ランの記録が継続するかを確認する。
6. 30分以上の連続動作、電池消費、実機メモリ、Garmin Connect 同期を記録する。結果はこのファイルの表に追記する。

## シミュレーター操作メモ

- 起動: `simulator.exe --device fr165m`
- ウィンドウタイトル: `CIQ Simulator - Forerunner® 165 Music (5.2.0)`
- メニューはネイティブメニュー。`PostMessage(hwnd, 0x0111, id, 0)` で操作できる。
  - Settings > Language > Japanese (jpn): id `6082`
  - Settings > Set Position: id `6167`（ダイアログで `35.6580, 139.7016` を入力）
  - Settings > Set GPS Quality: id `6048`（Last Known から Down x3 で Good）
- 物理ボタンはウィンドウ上の座標クリックで押せる（`SetCursorPos` + `mouse_event`）。
  - START: (640, 450)
  - BACK: (640, 700)
  - UP: 左側 x=130, y=450〜650 のいずれか
  - DOWN: 左側 x=130, y=700
- 日本語表示はシミュレーターの言語を `jpn` にしないと豆腐になる。`fr165m` の日本語フォントは `apac_jpn`。

## シミュレーターで確認済み / 未確認

確認済み（2026-12-26, SDK 9.3.0, fr165m）:

- `monkeyc` ビルド成功。Issue #11 時点のビルド統計: Code 18134 bytes / Data 221734 bytes / Total 239868 bytes (30.50% of 786432)、PRG 370540 bytes。
- Monkey C 単体テスト 79 件 PASS（`./scripts/test.ps1 -Device fr165m`）。Python テスト 31 件 PASS。
- 自由探索モード: GPS待機 → 候補一覧（近隣10駅、駅名・相対方向・直線距離）→ UP/DOWN 選択 → START 決定 → ナビ画面（駅名・路線名・矢印・距離）→ BACK で候補へ戻る。
- 駅巡りモード: BACK でモードメニュー（自由探索 / 駅めぐり 自動 / 駅めぐり 確認 / 駅めぐり 停止 / 終了）。候補一覧で START するとナビ開始。到着後は「到着」「次の駅」を表示し、確認式では START で次駅へ進む。自動式では到着後に次の未訪問駅へ切り替わる。
- 到着判定は目標代表点の半径75m以内で有効なGPSが連続3回。到着後10秒クールダウン。GPS喪失時は到着判定と自動切替を停止する。
- 候補再検索で選択中の駅IDが維持されること（単体テスト `testStateRefreshPreservesSelection`、シミュレーターで BACK 後に神泉が選択されたまま）。駅巡り中の目的駅IDも固定される（`testHopTargetStableWhileNavigating`）。
- GPS喪失（シミュレーターの GPS Quality を Not Available に変更）で「GPS待機」「位置情報を取得中」を表示し、候補を消すこと。
- データ範囲外（Set Position で 10.0, 10.0 に変更）で「データ範囲外」「対応地域外です」を表示し、ウォッチドッグで落ちないこと。
- 同名駅の識別（路線名併記）と長い駅名の切詰め。方向不明時は矢印を出さず「方向取得中」。
- メモリ計測: 収録データ 164296 bytes (20.9%)、合成 100/500/1000/5000、全国 9033 駅 350208 bytes (44.5%)。すべてシミュレーター上。
- `Position.getInfo()` のポーリングで緯度経度取得（35.658000, 139.701600）。
- 物理ボタン UP/DOWN/START/BACK の入力。fr165m では LIGHT/KEY_MENU がアプリに届かないため、モードメニューは BACK で開く。
- `ActivityRecording.createSession({:name=>"Station Hop Probe", :sport=>Activity.SPORT_GENERIC})` の start / stop / save / discard。
- アクティビティ記録: モードメニューの「記録 開始」で `ActivityRecording` セッションを開始し、「記録 一時停止 / 記録 再開 / 記録を保存して終了 / 記録を破棄して終了」を選べる。`Session.stop()` を一時停止、`Session.start()` を再開として扱う（SDK に pause/resume はない）。シミュレーターで `save=true` / `discard=true` を確認。FIT ファイルはシミュレーターの仮想ファイルシステムに保存され、ホストの `%APPDATA%\Garmin` には出ない。
- 記録中は候補画面右上に `REC`、一時停止中は `PAUSE` を表示する。モードメニューは11項目（自由探索 / 駅めぐり 自動 / 駅めぐり 確認 / 駅めぐり 停止 / 記録 一時停止・再開・開始 / 距離帯 / 未訪問のみ / コレクション / 履歴リセット / 記録を保存して終了 / 記録を破棄して終了）。
- メモリ使用量（シミュレーター表示）: Issue #6 時点で約498KB（上限763.6KB表示）。記録の有無で大きな差は見られなかった。Issue #5 時点では約214KBと表示されており、表示値の変動要因は未確認。実機での計測が必要。
- 日本語文字列の表示（シミュレーター言語 jpn）。

未確認（実機が必要）:

- 実機 Forerunner 165 Music へのインストールと動作。
- 実機のメモリ上限・起動時間・最寄り駅検索時間・電池消費。
- 全国データ（9033 駅）の実機動作。シミュレーターでは上限内だが、実機では未検証。
- `Position.enableLocationEvents` のコールバック（シミュレーターでは呼ばれなかったため、実装はポーリングを採用）。
- 実機 GPS の精度・更新間隔・電池消費。
- 実機での到着判定（75m/連続3回/10秒クールダウン）と振動、自動切替の体感。
- `ActivityRecording` の Garmin Connect 同期、標準ランとの記録差異（Issue #1 追加検証の指標比較表を含む）。
- コンパス / 停止時の方位、振動、実機の日本語フォント表示。
- Data Field としての動作（Issue #7 のプロトタイプ含む）と 1/2/3/4 分割レイアウト。

### Issue #10 のシミュレーター確認メモ

- 訪問済み駅は `Application.Storage` の `visited_ids` にカンマ区切りの駅IDで保存する。データ版は `visited_version` に保存し、`StationData.DATA_VERSION` と不一致なら履歴を破棄する。
- モードメニューは10項目。`未訪問のみ` は候補一覧と駅巡りの次駅検索を未訪問駅に絞り、`履歴リセット` は保存済み履歴を消去する。
- 単体テスト `testHistory*` / `testStateUnvisitedOnly` / `testStateResetHistory` / `testStatePersistentCount` で保存・読込・版不一致・破損・保存失敗・リセットを確認。シミュレーターの `File > Edit Persistent Storage > Edit Application.Storage data` で保存内容を確認できる。
- 保存失敗時は「履歴を保存できません」を表示し、セッション内の訪問済み集合は維持する。
- 実機での Application.Storage 永続化・アプリ再起動後の保持は未検証。

### Issue #11 のシミュレーター確認メモ

- モードメニューは11項目。`コレクション` を選ぶと、訪問駅数・未訪問駅数・達成率と地域別（首都圏 / 関西）の訪問数・達成率を表示する。
- シミュレーター（fr165m）で `コレクション` 画面を確認: `訪問 1 / 3973 駅`、`未訪問 3972 駅`、`達成率 0.0%`、`首都圏 1 / 2228 (0.0%)`、`関西 0 / 1745 (0.0%)`、フッター `UP/DOWN スクロール BACK 戻る`。
- モードメニューの11項目が画面内に収まるよう、行間を24px、フッターを y=430 に調整した。
- 単体テスト `testCollectionEmpty` / `testCollectionVisitedAndRegions` / `testCollectionPercentFormat` / `testCollectionIndexLookup` / `testCollectionScreenState` を追加。実機での表示・スクロールは未確認。

### Issue #7 のシミュレーター確認メモ

- Data Field 版は `manifest-datafield.xml` / `monkey-datafield.jungle` / `source/StationHopDataField.mc` / `source/StationHopDataFieldApp.mc` / `source/StationSearchOne.mc` / `data/StationDataFieldData.mc` で追加。`monkey-datafield.jungle` は `StationDataFieldData.mc` / `Geo.mc` / `StationSearchOne.mc` / `Nav.mc` / `StationHopDataFieldApp.mc` / `StationHopDataField.mc` のみをビルド対象にし、Device App 用の画面・状態・記録コードを含めない。`monkey.jungle` は `base.sourcePath = source` にして、Device App / テストビルドに `data/StationDataFieldData.mc` が混ざらないようにした。
- Data Field のエントリポイントは `StationHopDataFieldApp`（`Application.AppBase`）で、`getInitialView()` が `StationHopDataField` を返す。manifest の entry を DataField の View クラスにすると `Unexpected Type Error / Failed to start CIQ Application` で起動に失敗するため、必ず AppBase を指定する。
- ビルド結果: Code 4977 bytes / Data 134138 bytes / Total 139115 bytes / PRG 242412 bytes。Data Field の公式メモリ上限は `compiler.json` の `datafield` 262144 bytes (256 KB) で、139115 bytes は上限の約53.1%。シミュレーターの Data Field メモリ表示は 252.5 KB 上限だった。
- シミュレーターで `monkeydo bin/station-hop-field.prg fr165m` を直接実行すると Data Field が起動し、`GPS待機` を表示するところまでは確認した。`compute()` は `Activity.Info.currentLocation` を使うように変更し、`Position.getInfo()` の確保で起きていた `Out Of Memory Error` は再現しなくなった。ただしシミュレーターでは `currentLocation` が null のため `GPS待機` のままになる。検索ロジックは単体テスト `testStationSearchOneNearest` で確認した。実機での `currentLocation` の挙動は未確認。
- シミュレーターの `Simulation > Activity Select` でアクティビティを開始し、`Data Fields` メニューからデータフィールドを割り当てる検証は、メニュー操作の座標特定に時間がかかり未完了。1/2/3/4 分割レイアウトの欠け・視認性、標準ランのページループ内での表示、上/下スワイプで標準ページに戻れることは未確認。実機での Data Field 動作も未確認。
- 単体テストは 81 件が PASS（`testStationSearchOneNearest` を追加）。標準ランニングとの共存と Data Field のメモリ最適化は Issue #22 で追跡する。
- 実機 Forerunner 165 Music で確認: 最小 Data Field は `Hello` を表示して起動成功。フル版は `GARMIN\Apps` への USB コピー後に選択でき、`GPS待機` を表示するところまでは到達したが、固定のまま遷移しなかった。
- 原因: `compute()` が `Nav.relativeDirection(_pos, ...)` を呼び、モジュール変数 `_pos` が未代入 (null) だったため、常に `:valid => false / :reason => "no_info"` が返っていた。`Nav.computeRelative(_lat, _lon, info.currentHeading, ...)` に修正し、heading がない場合は矢印を省略して駅名と距離だけ表示する。
- 修正後のビルド: Code 4973 bytes / Data 134107 bytes / Total 139080 bytes / PRG 242300 bytes。Data Field 上限 262144 bytes の約53.1%。単体テスト 81 件 PASS。
- メモリ削減のため、Data Field の駅名は 3973 個の String 配列を廃止し、`NAME_CHUNKS`（3 チャンク、各 30000 バイト未満）+ `NAME_OFFSETS` + `NAME_CHUNK_STARTS` に圧縮した。Device App 側は `NAMES` に加えて同じチャンク表も持つ。

### Issue #9 のシミュレーター確認メモ

- モードメニューは8項目（自由探索 / 駅めぐり 自動 / 駅めぐり 確認 / 駅めぐり 停止 / 記録 一時停止・再開・開始 / 記録を保存して終了 / 記録を破棄して終了 / 距離帯）。
- 距離帯メニューは すべて / 1km未満 / 1〜3km / 3〜5km / 5km以上 の5項目。選択後、候補一覧の見出しに `近くの駅 1km未満` のように表示される。
- 自由探索で 1km未満 を選ぶと候補が2件に絞られることを確認。駅巡りモードで 5km以上 を選ぶと「駅めぐり完了」「距離帯に候補なし」を表示することを確認。
- 距離帯は候補一覧と駅巡りの次駅検索に適用される。目的駅は距離帯変更後も固定される（単体テスト `testDistanceBandKeepsTarget`）。
- 距離帯はセッション内のみ保持し、アプリ終了で「すべて」に戻る。

### Issue #6 のシミュレーター確認メモ

- 記録はモードメニューの「記録 開始」で手動開始する。モードメニューで一時停止・再開・保存・破棄を操作できる。
- 記録の保存は `Session.stop()` 後に `Session.save()`、破棄は `Session.stop()` 後に `Session.discard()`。どちらもシミュレーターで `true` を返した。
- シミュレーターの FIT ファイルはホストの `%APPDATA%\Garmin` には保存されず、シミュレーター内の仮想ファイルシステムに保存される。実機での Garmin Connect 同期は未検証。
- 画面更新は1秒（`Timer`）、候補再検索は移動50mまたは15秒。記録中も同じ周期で動く。
- 30分以上の連続動作・電池消費・実機メモリは未検証。シミュレーターのメモリ表示は 498.0/763.6 KB 前後で推移した。

### Issue #5 のシミュレーター確認メモ

- シミュレーターの GPS Quality はアプリ再読み込み後に Off へ戻ることがある。Set Position の後に Settings → Set GPS Quality で Good を選ぶ必要がある。
- モードメニューは BACK で開く。LIGHT/KEY_MENU は fr165m のシミュレーターでアプリに届かなかった。
- 到着画面のフッターは 390×390 の丸型で見切れないよう 2 行に分割した（例: `START 次へ` / `BACK 候補`）。
- 到着後の自動切替は、確認式で「到着 → 次の駅 → START で次駅へ」、自動式で「到着 → 次の未訪問駅へ切替」を確認した。実機での連続切替防止は未検証。

### Issue #4 のシミュレーター確認メモ

- 候補一覧のフッターは 390×390 の丸型で見切れないよう `UP/DOWN 選択 START` に短縮した。仕様の「START 決定」は候補選択後にナビ画面へ遷移することで満たす。
- 候補一覧は 10 行、選択行を白枠で反転表示。同名駅は `駅名 (路線名)` 形式。
- ナビ画面は駅名・路線名・矢印・距離・`BACK 候補` を表示。矢印は進行方向基準の相対方向。
- シミュレーターの GPS Quality は FIT データ用の設定だが、`Position.Info.accuracy` にも影響し、Not Available で GPS待機になることを確認した。
- 範囲外の位置ではグリッド索引の探索範囲を距離で打ち切り、総当たりへフォールバックしない（ウォッチドッグ対策）。

## ライセンス

- コード: MIT (`LICENSE`)
- 駅データ: 国土数値情報 N02 を利用条件に従って加工。データ部分は CC BY 4.0。詳細は `data/README.md` を参照。
