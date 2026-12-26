# station-hop

**Run freely. Follow the direction, not the route.**

駅の方向と直線距離だけを表示する、Garmin向けオフライン探索ランニングアプリ（開発予定）。

## 体験

- GPSから近くの駅を表示し、時計のボタンで目的地を選ぶ
- 大きな矢印と直線距離を見ながら、自分で道順を決める
- 駅巡りモードで到着するたびに次の未訪問駅を選ぶ
- ランニング中にスマートフォンや通信を必要としない

## 開発方針

最初の対象は Forerunner 165 Music / Connect IQ (Monkey C)。駅データは利用条件を確認した公開データを加工し、端末メモリと配布条件に応じて収録する。

現時点は仕様策定段階。実装・実機動作確認・ライセンス選定はこれから。

- [MVP仕様書](docs/SPEC.md)
- [開発エージェント向けルール](AGENTS.md)
- [Issue一覧](https://github.com/tonbiattack/station-hop/issues)

直線方向を示す探索補助であり、道路経路・安全な通行経路を保証するものではない。
