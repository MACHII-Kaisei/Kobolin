# phone_bridge_node

XIAO MG24 Senseを、iPhoneブリッジ用のBLEノードにするファームウェア。

## 役割

- iPhoneからBLEで受け取った`M,<0-255>\n`をD2のモーターPWMへ反映
- 内蔵IMUの揺れ値を0-255に変換し、BLE notifyでiPhoneへ送信
- モーター指令が途切れた場合は約900msで停止

## モーター制御

高速DCモーターを連続PWMで回すと細かい振動になりやすいため、受信した揺れのまとまりを固定長の1発だけのキックへ変換する。

- `35`以下: 停止扱い
- 入力が閾値を超えた瞬間だけ、PWM `230` で約22ms回す
- 1回蹴った後は約2.2秒、追加キックを禁止する
- 入力が約1.2秒静かになるまで再アームしない
- モーター駆動後は約2.6秒、自分のIMU揺れ通知を0にする

起き上がり小法師本体が戻る時間を待ち、自分のモーター振動を相手へ返さないことで、ブルブルと無限ループを抑える。

## BLE

- Service: `DE8A5AAC-A99B-C315-0C80-60D4CBB5BEEF`
- Motor write: `5B026510-4088-C297-46D8-BE6C7367BEEF`
- Shake notify: `5B026511-4088-C297-46D8-BE6C7367BEEF`

## 書き込み

```sh
arduino-cli compile --clean \
  --fqbn SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs \
  --build-path /tmp/kobolin_bridge_default \
  firmware/phone_bridge_node
```

複数のCMSIS-DAPがある場合は、OpenOCDで`adapter serial`を指定して書き込む。
