# 開発環境・検証メモ

対象機種: **Garmin Forerunner 165 Music (`fr165m`)**。Connect IQ SDK 9.3.0 / device API 5.2.0 で確認。

## アプリ種別の判断

- **Device App (`watch-app`) を採用**。物理ボタン (UP/DOWN/START/BACK) を直接扱え、独自の `ActivityRecording` を開始・保存・破棄できることをシミュレーターで確認した。
- Data Field は標準ラン画面との統合候補だが、ボタン入力を直接受け取れる前提にできないため MVP では採用しない。別 Issue で検証する。
- メモリ上限は `fr165m` で **786432 bytes (768 KB)**。`monkeyc --build-stats 0` で確認できる。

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
```

`scripts/build.ps1` は `CONNECTIQ_HOME` か `%APPDATA%\Garmin\ConnectIQ\Sdks\connectiq-sdk-*` の最新 SDK を自動で使う。

## 単体テスト

```powershell
./scripts/test.ps1 -Device fr165m
```

`monkeyc -t` でテスト用 PRG を作り、シミュレーター上で `monkeydo <prg> fr165m /t` を実行する。シミュレーターが起動していなければ `scripts/test.ps1` が起動する。テスト関数の戻り値型 `Boolean` を使うには `import Toybox.Lang;` が必要。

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

- `monkeyc` ビルド成功。ビルド統計: Code 1134 bytes / Data 686 bytes / Total 1820 bytes (0.23% of 786432)、PRG 100204 bytes（Issue #1 時点のプローブ）。
- 単体テスト `testSmoke` PASS。
- `Position.getInfo()` のポーリングで緯度経度取得（35.658000, 139.701600）。
- 物理ボタン UP/DOWN/START/BACK の入力。
- `ActivityRecording.createSession({:name=>"Station Hop Probe", :sport=>Activity.SPORT_GENERIC})` の start / stop / save / discard。
- 日本語文字列の表示（シミュレーター言語 jpn）。

未確認（実機が必要）:

- 実機 Forerunner 165 Music へのインストールと動作。
- `Position.enableLocationEvents` のコールバック（シミュレーターでは呼ばれなかったため、実装はポーリングを採用）。
- 実機 GPS の精度・更新間隔・電池消費。
- `ActivityRecording` の Garmin Connect 同期、標準ランとの記録差異。
- コンパス / 停止時の方位、振動、実機の日本語フォント表示。
- Data Field としての動作。

## ライセンス

- コード: MIT (`LICENSE`)
- 駅データ: 国土数値情報 N02 を利用条件に従って加工。データ部分は CC BY 4.0。詳細は `data/README.md` を参照。
