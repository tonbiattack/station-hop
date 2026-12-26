# 駅データ

`station-hop` の駅データは、国土交通省「国土数値情報（鉄道データ）」N02-24 を加工したものです。アプリは実行時に通信せず、このリポジトリに含めた加工済みデータだけを使います。

## 収録データ

| ファイル | 内容 |
| --- | --- |
| `data/stations.json` | 加工済みデータ（首都圏・関西、3973駅） |
| `source/StationData.mc` | 上記を Monkey C の配列に変換したもの |
| `data/fixtures/synthetic_stations.geojson` | 変換・統合・境界テスト用の合成 fixture |
| `data/raw/` | 取得した原本（`.gitignore` 済み、コミットしない） |

### 出典・ライセンス

- 出典: 国土交通省「国土数値情報（鉄道データ）」N02-24
- データ基準日: 2024-12-31
- 取得日: 2026-12-26
- ライセンス: CC BY 4.0（2020年以降の国土数値情報）
- 出典ページ: <https://nlftp.mlit.go.jp/ksj/gml/datalist/KsjTmplt-N02-2024.html>
- 入力ファイル SHA-256: `504eefd4411cd0fd3ad9a50f35da2f5da07949d5144ded7630df0972f8deaac7`

再配布・利用の条件は取得時点のものです。公開・配布の前に、最新の利用規約と出典表記を確認してください。

## スキーマ

`data/stations.json`:

```json
{
  "meta": {
    "source": "国土数値情報 鉄道データ N02-24",
    "sourceUrl": "https://nlftp.mlit.go.jp/ksj/gml/datalist/KsjTmplt-N02-2024.html",
    "license": "CC BY 4.0",
    "attribution": "国土交通省「国土数値情報（鉄道データ）」",
    "dataDate": "2024-12-31",
    "downloaded": "2026-12-26",
    "inputSha256": "...",
    "regions": ["kanto", "kansai"],
    "count": 3973,
    "quantizeScale": 100000,
    "transform": "..."
  },
  "stations": [
    {
      "id": 1589,
      "group": "001589",
      "name": "駅名",
      "line": "路線名",
      "operator": "事業者名",
      "lat": 3719839,
      "lon": 13878004,
      "members": 1,
      "groups": 1,
      "region": "kanto"
    }
  ]
}
```

- `id`: 安定した整数 ID。MLIT のグループコード（`N02_005g`）または駅コード（`N02_005c`）を整数化したもの。重複するグループコードは、名前を含む SHA-1 から決定的に代替 ID を割り当てる。
- `group`: 元データのグループコード。
- `name` / `line` / `operator`: 元データの駅名・路線名・事業者名。
- `lat` / `lon`: 1e-5 度単位の整数（`quantizeScale = 100000`）。約 1.1 m の分解能。
- `members`: 統合した元フィーチャ数。
- `groups`: 統合した MLIT グループ数。
- `region`: 粗い地域フィルタの結果（`kanto` / `kansai` / `japan`）。

## 変換規則

1. N02 の駅 LineString から、弧長の中点を代表点として求める。Point はその座標、MultiLineString は最長の構成線分の中点を使う。
2. `N02_005g`（MLIT の同一駅グループ）と駅名でグループ化する。
3. 同じ駅名のグループが 500 m 以内なら統合する。500 m を超える同名駅は別駅として残す。
4. 統合後の駅の代表点は、含まれる全フィーチャの代表点の重心とする。
5. 表示用の路線名・事業者名は、重心に最も近いグループのものを使う（同距離なら ID 順）。
6. 座標を 1e-5 度に量子化する。
7. 地域フィルタ（`kanto` / `kansai`）で収録対象を絞る。`japan` は計測用の全国フィルタで、アプリの既定データには使わない。

地域フィルタは行政境界ではなく、次の粗い緯度経度範囲です。

| region | lat_min | lat_max | lon_min | lon_max |
| --- | --- | --- | --- | --- |
| kanto | 34.8 | 37.2 | 138.4 | 141.0 |
| kansai | 33.4 | 35.8 | 134.2 | 136.6 |
| japan | 20.0 | 46.0 | 122.0 | 154.0 |

## 再生成

原本を `data/raw/N02-24_GML.zip` に置いて、次を実行します。

```powershell
python tools/station_pipeline.py `
  --input data/raw/N02-24_GML.zip `
  --output data/stations.json `
  --mc-output source/StationData.mc `
  --regions kanto,kansai `
  --downloaded 2026-12-26
```

全国データを計測用に生成する場合:

```powershell
python tools/station_pipeline.py `
  --input data/raw/N02-24_GML.zip `
  --output data/measure/national.json `
  --mc-output data/measure/StationData.national.mc `
  --regions japan `
  --downloaded 2026-12-26
```

`tools/station_pipeline.py` は Python 3 の標準ライブラリだけで動きます。`data/measure/` は計測用の一時出力で、コミットしません。

## テスト

```powershell
# データ変換・統合・検索の Python テスト
python -m unittest discover -s tests -v

# Monkey C の距離計算・検索テスト
./scripts/test.ps1 -Device fr165m
```

Python テストは、Haversine、量子化、弧長中点、同一駅の統合、同名別駅の分離、重複 ID の解消、地域境界、最寄り駅の上位 10 件・タイブレーク・最大距離・空結果、グリッド索引と総当たりの一致、fixture からの再生成を確認します。

## メモリ計測

`fr165m` シミュレーター（SDK 9.3.0 / device API 5.2.0）で、`System.getSystemStats().usedMemory` を計測しました。アプリのメモリ上限は 786432 bytes（768 KB）です。

| データ | 駅数 | usedMemory (bytes) | 上限比 |
| --- | ---: | ---: | ---: |
| 収録データ（首都圏・関西） | 3973 | 164296 | 20.9% |
| 合成 100 | 100 | 16648 | 2.1% |
| 合成 500 | 500 | 33048 | 4.2% |
| 合成 1000 | 1000 | 53552 | 6.8% |
| 合成 5000 | 5000 | 221552 | 28.2% |
| 全国 N02（計測のみ） | 9033 | 350208 | 44.5% |

- 計測は `./scripts/measure_memory.ps1 -Device fr165m -Sizes 100,500,1000,5000 -National` で再実行できます。
- `System.getSystemStats().totalMemory` はシミュレーターが報告する端末メモリ（8384016 bytes）で、アプリ上限の 786432 bytes とは別です。
- 全国データはシミュレーターのメモリ上限内に収まりましたが、**実機では未検証**です。実機のメモリ・起動時間・検索時間・電池消費を確認するまで、全国対応をサポート済みとは表記しません。
- 収録データは 3973 駅で、シミュレーター上では上限の約 21% を使用しています。実機の動作確認は別途必要です。

## 既知の制約

- 駅の代表点は駅線形の中点であり、駅入口や改札の位置ではありません。
- 同名駅の 500 m 統合は経験的な規則です。実際の乗換可否や駅舎の一体性を保証しません。
- 地域フィルタは粗い矩形で、隣接県の駅を含むことがあります。
- 全国データは計測用に生成できるだけで、アプリの既定ビルドには含めていません。
