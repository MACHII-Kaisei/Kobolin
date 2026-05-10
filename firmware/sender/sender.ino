// 送信側 (XIAO A)
// protocol_stack=ble_silabs でビルドすること

#include <ezBLE.h>
#include "LSM6DS3.h"
#include "Wire.h"

LSM6DS3 imu(I2C_MODE, 0x6A);

void setup() {
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);

  if (imu.begin() != 0) {
    Serial.println("IMU init failed");
    while (1);
  }

  Serial.println("BLE server starting...");
  ezBLE.beginServer();
  while (!ezBLE.connected()) {
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
    delay(200);
  }
  digitalWrite(LED_BUILTIN, HIGH);
  Serial.println("Connected!");
}

void loop() {
  if (!ezBLE.connected()) return;

  float ax = imu.readFloatAccelX();
  float ay = imu.readFloatAccelY();
  float az = imu.readFloatAccelZ();

  float magnitude = sqrt(ax * ax + ay * ay + az * az) - 1.0f;
  if (magnitude < 0) magnitude = 0;

  // 感度を上げる: 0〜1.5g の揺れを 0〜255 にマッピング
  int value = (int)constrain(magnitude / 1.5f * 255.0f, 0, 255);

  ezBLE.println(value);

  Serial.print("mag="); Serial.print(magnitude, 3);
  Serial.print(" val="); Serial.println(value);

  delay(50);
}
