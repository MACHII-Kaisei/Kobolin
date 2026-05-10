# phone-internet-mvp

iPhone 2台でインターネット越しの送受信だけを確認するMVP。
BLE、加速度センサー、XIAO連携はまだ入れない。

## 構成

- iPhone A: Role A
- iPhone B: Role B
- 通信: MQTT over WebSocket
- Broker: `broker.emqx.io`、失敗時に`test.mosquitto.org`へフォールバック

同じRoom IDを入れた2台だけで値を送受信する。

## 起動

PCでこのディレクトリを配信する。

```sh
cd apps/phone-internet-mvp
python3 -m http.server 5173
```

同じWi-Fi上のiPhoneで開く。

```text
http://<PCのIPアドレス>:5173
```

2台のiPhoneで同じRoom IDにして、片方をRole A、もう片方をRole Bにする。
片方で値を送ると、もう片方のRemote Valueに届く。

## 遠隔地で試す場合

このHTML自体をインターネットから開ける場所に置く。

候補:

- GitHub Pages
- Netlify
- Vercel
- Cloudflare Pages

通信自体は公開MQTTブローカーへWebSocket接続するので、ページを開ければ別ネットワークのiPhone間でも送受信できる。

## 注意

公開MQTTブローカーはMVP確認用。
最終デモではFirebase Realtime Database、Supabase Realtime、または自前WebSocketサーバーへ置き換える方が安定する。
