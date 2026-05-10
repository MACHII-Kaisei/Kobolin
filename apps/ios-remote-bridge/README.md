# ios-remote-bridge

iPhone 2台とXIAO MG24 2台で、インターネット経由の値を近くのXIAOへBLE転送するMVP。

## 構成

```text
iPhone A
  <- BLE notify
  <- XIAO A shake
  -> MQTT over TLS
  -> iPhone B
  -> BLE
  -> XIAO B
  -> Motor B

iPhone B
  <- BLE notify
  <- XIAO B shake
  -> MQTT over TLS
  -> iPhone A
  -> BLE
  -> XIAO A
  -> Motor A
```

## 現在できること

- iPhone同士でRoom ID / Roleを使ってMQTT通信
- 受信したRemote Valueを、近くのXIAOへBLEで`M,<value>\n`として書き込み
- 近くのXIAOの揺れ値をBLE notifyで受け取り、MQTTで相手側へ送信
- 近くのXIAOだけを回すテストボタン

## XIAO側

XIAOには`../../firmware/phone_bridge_node/phone_bridge_node.ino`を書き込む。

このファームウェアは以下のBLE特性を持つ。

- motor write: `5B026510-4088-C297-46D8-BE6C7367BEEF`
- shake notify: `5B026511-4088-C297-46D8-BE6C7367BEEF`

## iPhoneへ入れる

1. `KobolinRemoteBridge.xcodeproj`をXcodeで開く
2. Target `KobolinRemoteBridge` の Signing & Capabilities で自分のTeamを選ぶ
3. iPhoneをMacへ接続する
4. Run destinationに実機iPhoneを選ぶ
5. Runする
6. もう1台にも同じアプリを入れる

## 動作確認

1. iPhone AをXIAO Aの近くに置く
2. iPhone BをXIAO Bの近くに置く
3. 両方のアプリで同じRoom IDを入力
4. iPhone AはRole A、iPhone BはRole Bにする
5. 両方でInternetが`接続済み`、Bluetoothが`BLE書込/通知OK`になるまで待つ
6. 片方のXIAOを揺らすと、そのiPhoneの`Local Shake`が変わる
7. 相手側iPhoneの`Remote Value`が変わり、相手側XIAOのモーターが回る
8. iPhone Aで値を送信するとXIAO Bのモーターが回る
9. iPhone Bで値を送信するとXIAO Aのモーターが回る

## 注意

- Safari/GitHub PagesだけではiPhoneからBLE接続できないため、ここからはiOSアプリが必要
- MQTTは`broker.emqx.io:8883`へTLS接続している
- 公開ブローカーはMVP用。最終デモでは専用ブローカーやFirebase/Supabaseへの置き換えを検討する
- `Local Shake`が変わらない場合は、XIAOの通知ファーム書き込みまたはBLE接続側を確認する
- `Local Shake`は変わるが相手のモーターが回らない場合は、Room/Role/MQTT/相手側BLE書き込みを確認する
