# phone_motor_receiver

スマホ2台中継構成のMVE用XIAOスケッチ。

このスケッチでは、XIAOはスマホからBLEで受け取ったモーター値だけをD2へ出力する。
加速度センサーは使わない。

## BLE

Advertised name:

- デフォルト: `KobolinMotor`
- 書き込み時に`NODE_NAME`で変更可能

ezBLE service UUID:

```text
de8a5aac-a99b-c315-0c80-60d4cbb5beef
```

ezBLE data characteristic UUID:

```text
5b026510-4088-c297-46d8-be6c7367beef
```

スマホからdata characteristicへASCIIで書き込む:

```text
M,0
M,180
M,255
```

末尾は改行`\n`推奨。

## 書き込み例

```sh
arduino-cli compile --upload \
  -p <PORT> \
  --fqbn SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs \
  --build-property 'compiler.cpp.extra_flags=-DNODE_NAME=\"KobolinMotorA\"' \
  firmware/phone_motor_receiver
```

2台を同時にPCへ接続している場合は、通常のアップロードで対象を取り違えることがある。
その場合は`shake_motor_pair`で行ったようにOpenOCDの`adapter serial`で対象を固定して書き込む。
