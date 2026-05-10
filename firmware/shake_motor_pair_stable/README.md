# shake_motor_pair_stable

2026-05-03時点で実機動作確認できた安定版の保管用コピー。
作業中の変更は`../shake_motor_pair/`で行い、このディレクトリは復帰用として残す。

XIAO MG24 Senseを2台使い、どちらか一方を揺らすと相手側のモーターが回る双方向デモ用スケッチ。

## 通信方法

- BLEを使用する
- `ezBLE`はserver/clientの1対1接続が必要
- 接続後は双方向通信できるため、片方だけserver、もう片方だけclientにする
- 各XIAOは「自分の揺れ」を相手へ送信し、「相手の揺れ」で自分のモーターを駆動する

## 書き込み

接続済みの1台にはserver側を書き込み済み。

もう1台をUSB接続して、`arduino-cli board list`でポートを確認してから次を実行する。

```sh
arduino-cli upload -p <PORT> \
  --fqbn SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs \
  --build-property 'compiler.cpp.extra_flags=-DNODE_IS_SERVER=0' \
  firmware/shake_motor_pair_stable
```

ビルドだけ確認する場合:

```sh
arduino-cli compile \
  --fqbn SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs \
  --build-property 'compiler.cpp.extra_flags=-DNODE_IS_SERVER=0' \
  firmware/shake_motor_pair_stable
```

2台を同時にPCへ接続している場合、OpenOCDの自動選択で意図しない方へ書き込まれることがある。
確実にするには、1台ずつ接続して書き込むか、OpenOCDの`adapter serial`でCMSIS-DAPのUSBシリアル番号を指定する。

## 配線

スケッチのデフォルトは、トランジスタのベース/ゲート抵抗をXIAOの`D2`へ接続する想定。

モーター駆動回路はローサイドスイッチング:

- `5V`: XIAOの`5V`、モーター+、ダイオードのカソード
- `GND`: XIAOの`GND`、トランジスタのエミッタ/ソース
- `D2`: 抵抗経由でベース/ゲート
- コレクタ/ドレイン: モーター-、ダイオードのアノード

## 調整値

- 揺れを拾いすぎる場合: `SHAKE_START_G`を上げる
- 揺れに反応しにくい場合: `SHAKE_START_G`を下げる
- モーターが回り始めない場合: `MOTOR_MIN_PWM`を上げる
- 配線を変えた場合: `MOTOR_PIN`を実際の制御ピンへ変更する

## BLEが途切れる場合

まず疑う順番:

- モーターの電源ノイズ: モーター電源ラインに100uF以上、XIAOの5V/GND近くに100uF以上、モーター端子間に0.1uFを追加する
- 電源容量不足: モーター電源とXIAO電源を分け、GNDだけ共通にする
- 配置: XIAOのアンテナ周辺をモーター、金属、手、配線の束から離す
- 距離: BLE直結は近距離向けなので、壁や人を挟むと切れやすい
- 送信過多: このスケッチでは安定性優先で送信を約6.7Hzに落としている

遠距離で動かす場合、XIAO MG24同士のBLE直結だけではなく中継が必要。
スマホを使うなら「各XIAOの近くにスマホを1台ずつ置き、スマホ同士はインターネットで通信し、スマホが近くのXIAOへBLEで命令する」構成にする。
