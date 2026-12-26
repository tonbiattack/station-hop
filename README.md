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

- [MVP仕様書](docs/SPEC.md)
- [開発環境・検証メモ](docs/DEV_ENV.md)
- [開発エージェント向けルール](AGENTS.md)
- [Issue一覧](https://github.com/tonbiattack/station-hop/issues)

## ビルドとテスト

```powershell
./scripts/build.ps1 -Device fr165m -Output bin/station-hop.prg
./scripts/test.ps1 -Device fr165m
python -m unittest discover -s tests -v
```

署名鍵は `keys/` に置き、コミットしない。詳細は [docs/DEV_ENV.md](docs/DEV_ENV.md) を参照。

## 駅データ

首都圏・関西の 3973 駅を収録しています。国土数値情報 N02-24（CC BY 4.0）を加工したもので、出典・変換規則・メモリ計測は [data/README.md](data/README.md) を参照してください。全国データは計測のみで、既定ビルドには含めていません。

## 方向表示の考え方

目的地までの直線距離は Haversine、方向は真北基準の初期方位角と GPS の進行方向（`Position.Info.heading`）の差から求めます。矢印は「時計の向き」ではなく「GPS が示す進行方向」を基準にした相対方向です。停止中や方位が取得できない場合は矢印を出さず、方向取得中として扱います。実際に通れる道は自分で判断してください。

## ライセンス

- コード: [MIT](LICENSE)
- 駅データ: 国土数値情報 N02 を利用条件に従って加工（CC BY 4.0）。詳細は [data/README.md](data/README.md) を参照。

直線方向を示す探索補助であり、道路経路・安全な通行経路を保証するものではない。
