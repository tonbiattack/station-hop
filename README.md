# station-hop

**Run freely. Follow the direction, not the route.**

駅の方向と直線距離だけを表示する、Garmin向けオフライン探索ランニングアプリ（開発中）。

## 体験

- GPSから近くの駅を表示し、時計のボタンで目的地を選ぶ
- 大きな矢印と直線距離を見ながら、自分で道順を決める
- 駅巡りモードで到着するたびに次の未訪問駅を選ぶ
- ランニング中にスマートフォンや通信を必要としない

## 開発方針

最初の対象は Forerunner 165 Music / Connect IQ (Monkey C)。駅データは利用条件を確認した公開データを加工し、端末メモリと配布条件に応じて収録する。

現時点は Forerunner 165 Music 向けの Device App として、Connect IQ SDK でのビルド・単体テスト・シミュレーター検証を進めている段階。実機動作確認は未実施。

## 現在の実装（Issue #1〜#11、#7 はプロトタイプ）

- 自由探索モード: GPS待機 → 近隣10駅の候補一覧 → UP/DOWN で選択 → START で決定 → ナビ画面（駅名・相対方向矢印・直線距離）→ BACK で候補へ戻る。
- 候補は移動50mまたは15秒経過で再検索し、選択中の駅IDを維持する。決定後は目的駅IDを固定する。
- GPS喪失時は「GPS待機」、データ範囲外は「データ範囲外」を表示し、古い位置を現在値として表示しない。
- 同名駅は路線名を併記し、長い駅名は切詰める。方向が取得できない場合は矢印を出さず「方向取得中」とする。
- 駅巡りモード: BACK でモードメニューを開き、自由探索 / 駅めぐり 自動 / 駅めぐり 確認 / 駅めぐり 停止 / 記録 開始・一時停止・再開 / 距離帯 / 未訪問のみ / コレクション / 履歴リセット / 記録を保存して終了 / 記録を破棄して終了 を選択。到着は目標代表点の半径75m以内で有効なGPSが連続3回。到着後は10秒クールダウンし、未訪問の近隣駅（最大5km）へ自動・確認・停止の設定に従って切り替える。訪問済みは端末の Application.Storage に保存し、アプリ再起動後も保持する。
- 駅巡り中のGPS喪失は到着判定と自動切替を停止する。候補が尽きた場合は「駅めぐり完了」を表示する。
- 距離帯フィルタ: モードメニューの「距離帯」から すべて / 1km未満 / 1〜3km / 3〜5km / 5km以上 を選べる。候補一覧と駅巡りの次駅検索に適用し、候補一覧の見出しに現在の距離帯を表示する。距離帯に候補がない場合は「距離帯に候補なし」、データ範囲外は「データ範囲外」と表示する。距離帯はセッション内のみ保持する。
- 訪問済み駅の永続化: 訪問済み駅IDを `Application.Storage` にカンマ区切りで保存し、起動時に読み込む。保存先キーは `visited_ids`、データ版キーは `visited_version`。データ版が変わった場合は履歴を破棄する。モードメニューの「未訪問のみ」で候補を未訪問駅に絞り、「履歴リセット」で保存済み履歴を消去できる。保存失敗時は「履歴を保存できません」と表示し、セッション内の訪問済み集合は維持する。
- コレクション: モードメニューの「コレクション」で、訪問駅数・未訪問駅数・達成率と地域別（首都圏 / 関西）の訪問数を表示する。UP/DOWN で地域をスクロールし、BACK で候補一覧へ戻る。地域別の分母は `StationData.REGION_COUNTS` を使う。
- アクティビティ記録: モードメニューの「記録 開始」で `ActivityRecording` セッションを開始し、一時停止/再開、保存して終了、破棄して終了を選べる。記録は Garmin Connect 同期を想定した FIT ファイル。画面更新は1秒、候補再検索は移動50mまたは15秒。記録の一時停止は `Session.stop()`、再開は `Session.start()` を使う（SDK に pause/resume はない）。シミュレーターのメモリ表示は約498KB（上限763.6KB表示）で、記録の有無による大きな差は見られなかった。実機計測が必要。
- Data Field 版（Issue #7 / #22）: 標準ラン画面で使う最小プロトタイプ。最寄り駅名・相対方向矢印・直線距離を表示する。ビルドは `./scripts/build.ps1 -Device fr165m -Jungle monkey-datafield.jungle -Output bin/station-hop-field.prg`。`compute()` は `Activity.Info.currentLocation` を使い、シミュレーターでは `currentLocation` が null のため `GPS待機` 表示になるが、`Out Of Memory Error` は再現しない。検索ロジックは単体テスト `testStationSearchOneNearest` で確認（81 件 PASS）。アクティビティへのデータフィールド割当て、標準ランのページループ内での表示、上/下スワイプでの標準ページ復帰は未確認。実機確認も未実施。標準ランニングとの共存とメモリ最適化は Issue #22 で追跡する。
- Issue #1/#2 に追加された標準ラン記録比較・メモリ上限の公式確認・Data Field の 1/2/3/4 分割レイアウト検証は、実機未確認のため [docs/DEV_ENV.md](docs/DEV_ENV.md) に未確認として整理している。実機検証手順も同ファイルに記載。

- [MVP仕様書](docs/SPEC.md)
- [開発環境・検証メモ](docs/DEV_ENV.md)
- [開発エージェント向けルール](AGENTS.md)
- [Issue一覧](https://github.com/tonbiattack/station-hop/issues)

## ビルドとテスト

```powershell
./scripts/build.ps1 -Device fr165m -Output bin/station-hop.prg
./scripts/build.ps1 -Device fr165m -Jungle monkey-datafield.jungle -Output bin/station-hop-field.prg
./scripts/test.ps1 -Device fr165m
python -m unittest discover -s tests -v
```

署名鍵は `keys/` に置き、コミットしない。詳細は [docs/DEV_ENV.md](docs/DEV_ENV.md) を参照。

CI は GitHub Actions の `python-tests` が駅データ変換テストを実行する。Connect IQ のビルド・単体テストは、SDK と署名鍵を用意した self-hosted Windows ランナーで `workflow_dispatch` 実行する（リポジトリ秘密 `CONNECTIQ_SDK_HOME` と `CONNECTIQ_SIGNING_KEY` が必要。署名鍵は base64 の DER で、コミットしない）。

## 配布・インストール（開発ビルド）

MVP は Connect IQ Store 未公開の開発ビルドです。Forerunner 165 Music (`fr165m`) のみを対象にしています。

1. Connect IQ SDK と開発者署名鍵を用意する（[docs/DEV_ENV.md](docs/DEV_ENV.md)）。
2. `./scripts/build.ps1 -Device fr165m -Output bin/station-hop.prg` で PRG を作る。
3. 時計を USB 接続し、`monkeydo bin/station-hop.prg fr165m` でインストールする。
4. 時計のアプリ一覧から `Station Hop` を起動する。更新時は同じ手順で上書きする。

配布物は `bin/station-hop.prg` と `source/`、`resources/`、`data/`、`tools/`、`scripts/` です。`keys/`、`data/raw/`、`data/measure/` は配布・コミットしません。Connect IQ Store への公開、Garmin Express での配布、他機種向けビルドは未対応です。

## オフライン動作と制約

- 駅データはアプリに埋め込み、実行時にネットワーク・スマートフォン・API キーを使わない。GPS と時計のボタンだけで動作する。
- 表示するのは駅の方向と直線距離であり、道路経路・通行可能経路・安全な経路を保証しない。実際に通れる道は利用者が判断する。
- 駅データは首都圏・関西の 3973 駅。範囲外では「データ範囲外」と表示する。
- 訪問済み駅は端末の `Application.Storage` に保存され、アプリ再起動後も保持される。データ版が変わると履歴は破棄される。記録の保存先は Garmin Connect の FIT 同期を想定しているが、実機での同期は未検証。
- 実機 Forerunner 165 Music での動作・電池消費・Garmin Connect 同期は未検証。標準ランとの記録指標比較と Data Field の分割レイアウト検証も未確認。シミュレーター結果と実機検証手順は [docs/DEV_ENV.md](docs/DEV_ENV.md) に記載する。

## 駅データ

首都圏・関西の 3973 駅を収録しています。国土数値情報 N02-24（CC BY 4.0）を加工したもので、出典・変換規則・メモリ計測は [data/README.md](data/README.md) を参照してください。全国データは計測のみで、既定ビルドには含めていません。

## 方向表示の考え方

目的地までの直線距離は Haversine、方向は真北基準の初期方位角と GPS の進行方向（`Position.Info.heading`）の差から求めます。矢印は「時計の向き」ではなく「GPS が示す進行方向」を基準にした相対方向です。停止中や方位が取得できない場合は矢印を出さず、方向取得中として扱います。実際に通れる道は自分で判断してください。

## ライセンス

- コード: [MIT](LICENSE)
- 駅データ: 国土数値情報 N02 を利用条件に従って加工（CC BY 4.0）。詳細は [data/README.md](data/README.md) を参照。

直線方向を示す探索補助であり、道路経路・安全な通行経路を保証するものではない。
