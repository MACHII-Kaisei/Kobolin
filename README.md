# Kobolin

🏆 [hack-1.com](https://hack-1.com/) にて開催されたハッカソンでグランプリ（最優秀賞）を受賞しました。

<img src="docs/poster.jpg" width="100%" alt="Kobolin poster">

<img src="docs/report.png" width="100%" alt="Kobolin report">

Kobolinは、起き上がり小法師をIoT化した試作品です。2台のiPhoneがインターネット経由で振動データを交換し、それぞれ近くのXIAO MG24にBLEで中継してモーターを駆動します。

## リポジトリ構成

```text
Kobolin/
├── apps/
│   ├── ios-remote-bridge/      # iOSアプリ: MQTT + BLEブリッジ
│   └── phone-internet-mvp/     # ブラウザのみのMQTT通信テスト
└── firmware/
    ├── phone_bridge_node/      # メインのXIAO MG24 BLE + IMU + モーターファームウェア
    ├── phone_motor_receiver/   # IMUなしのBLEモーター受信機
    ├── shake_motor_pair/       # XIAO同士の直接BLEデモ
    └── *_test/                 # 基板・BLE・IMU・LED・モーターの動作確認用
```

## メインデモ

以下の2つを組み合わせて使用します。

- iOSアプリ: `apps/ios-remote-bridge`
- XIAOファームウェア: `firmware/phone_bridge_node`

全体の流れ:

```text
XIAO Aを振る -> iPhone A -> MQTT -> iPhone B -> BLE -> XIAO Bのモーター
XIAO Bを振る -> iPhone B -> MQTT -> iPhone A -> BLE -> XIAO Aのモーター
```

## ハードウェア

- iPhone x 2
- Seeed Studio XIAO MG24 Sense x 2
- DCモーター x 2
- ローサイドスイッチング用のモータードライバー部品

ファームウェアはモーター制御ピンを `D2` と想定しています。

## ビルドについて

- Xcodeで `apps/ios-remote-bridge/KobolinRemoteBridge.xcodeproj` を開き、署名チームを選択してください。
- XIAOのスケッチは `arduino-cli` とSilicon Labs XIAO MG24ボードパッケージでビルドします。
- `Tools > Protocol stack > BLE (Silabs)` を選択するか、各ファームウェアのREADMEに記載のFQBNオプションを使用してください。

## 通信

- iPhone間: MVPテスト用にパブリックブローカーを使ったMQTT over TLS
- iPhoneとXIAO間: BLE GATT
- メインBLEサービス: `DE8A5AAC-A99B-C315-0C80-60D4CBB5BEEF`
- モーター書き込み特性: `5B026510-4088-C297-46D8-BE6C7367BEEF`
- 振動通知特性: `5B026511-4088-C297-46D8-BE6C7367BEEF`

パブリックMQTTブローカーはデモ・テスト用です。より安定した運用には専用ブローカーやリアルタイムバックエンドの利用を推奨します。
