// 受信側 (XIAO B)
// protocol_stack=ble_silabs でビルドすること

#include <ezBLE.h>

const int MOTOR_PIN = D2;
const int DECAY_MS  = 400;

int currentValue = 0;
unsigned long lastReceivedAt = 0;
String rxBuffer = "";

void setup() {
  Serial.begin(115200);
  pinMode(MOTOR_PIN, OUTPUT);
  pinMode(LED_BUILTIN, OUTPUT);
  analogWrite(MOTOR_PIN, 0);

  Serial.println("BLE client starting...");
  ezBLE.beginClient();
  while (!ezBLE.connected()) {
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
    delay(200);
  }
  digitalWrite(LED_BUILTIN, HIGH);
  Serial.println("Connected!");
}

void loop() {
  // 受信データを1文字ずつ溜めて改行で数値に変換
  while (ezBLE.available()) {
    char c = (char)ezBLE.read();
    if (c == '\n') {
      if (rxBuffer.length() > 0) {
        currentValue = rxBuffer.toInt();
        lastReceivedAt = millis();
        Serial.print("Received: "); Serial.println(currentValue);
        rxBuffer = "";
      }
    } else if (c >= '0' && c <= '9') {
      rxBuffer += c;
    }
  }

  // 余韻時間を超えたら停止
  if (millis() - lastReceivedAt > DECAY_MS) {
    currentValue = 0;
  }

  // 閾値5以上でモーター駆動
  int motorValue = (currentValue > 5) ? currentValue : 0;
  analogWrite(MOTOR_PIN, motorValue);
  digitalWrite(LED_BUILTIN, motorValue > 0 ? HIGH : LOW);

  delay(20);
}
