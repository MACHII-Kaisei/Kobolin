// 起き上がり小法師 - 共通ファームウェア
// protocol_stack=ble_silabs でビルドすること
//
// 役割の決め方:
//   D3 を GND に繋ぐ → クライアント
//   D3 を何も繋がない → サーバー

#include <ezBLE.h>
#include "LSM6DS3.h"
#include "Wire.h"

const int MOTOR_PIN = D2;
const int ROLE_PIN  = D3;
const int DECAY_MS  = 400;

LSM6DS3 imu(I2C_MODE, 0x6A);
bool isServer = false;

int motorValue = 0;
unsigned long lastReceivedAt = 0;
String rxBuffer = "";

void connectBLE() {
  Serial.println("Connecting...");
  if (isServer) {
    ezBLE.beginServer();
  } else {
    ezBLE.beginClient();
  }
  while (!ezBLE.connected()) {
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
    delay(200);
  }
  digitalWrite(LED_BUILTIN, HIGH);
  Serial.println("Connected!");
}

void setup() {
  Serial.begin(115200);
  pinMode(MOTOR_PIN, OUTPUT);
  pinMode(LED_BUILTIN, OUTPUT);
  pinMode(ROLE_PIN, INPUT_PULLUP);
  analogWrite(MOTOR_PIN, 0);

  if (imu.begin() != 0) {
    Serial.println("IMU init failed");
    while (1);
  }

  isServer = (digitalRead(ROLE_PIN) == HIGH);
  Serial.print("Role: "); Serial.println(isServer ? "SERVER" : "CLIENT");

  connectBLE();
}

void loop() {
  // 切断されたら再接続
  if (!ezBLE.connected()) {
    Serial.println("Disconnected. Reconnecting...");
    digitalWrite(LED_BUILTIN, LOW);
    motorValue = 0;
    analogWrite(MOTOR_PIN, 0);
    delay(500);
    connectBLE();
    return;
  }

  // 自分の揺れを送信
  float ax = imu.readFloatAccelX();
  float ay = imu.readFloatAccelY();
  float az = imu.readFloatAccelZ();
  float magnitude = sqrt(ax * ax + ay * ay + az * az) - 1.0f;
  if (magnitude < 0) magnitude = 0;
  int sendVal = (int)constrain(magnitude / 1.5f * 255.0f, 0, 255);
  ezBLE.println(sendVal);
  Serial.print("Send:"); Serial.println(sendVal);

  // 相手の揺れを受信
  while (ezBLE.available()) {
    char c = (char)ezBLE.read();
    if (c == '\n') {
      if (rxBuffer.length() > 0) {
        motorValue = rxBuffer.toInt();
        lastReceivedAt = millis();
        Serial.print("Recv:"); Serial.println(motorValue);
        rxBuffer = "";
      }
    } else if (c >= '0' && c <= '9') {
      rxBuffer += c;
    }
  }

  // 余韻後に停止
  if (millis() - lastReceivedAt > DECAY_MS) {
    motorValue = 0;
  }

  int pwm = (motorValue > 5) ? motorValue : 0;
  analogWrite(MOTOR_PIN, pwm);

  delay(50);
}
