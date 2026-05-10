#include "LSM6DS3.h"
#include "Wire.h"

LSM6DS3 imu(I2C_MODE, 0x6A);

void setup() {
  Serial.begin(115200);
  while (!Serial);

  if (imu.begin() != 0) {
    Serial.println("IMU初期化失敗");
    while (1);
  }
  Serial.println("IMU初期化OK");
}

void loop() {
  float ax = imu.readFloatAccelX();
  float ay = imu.readFloatAccelY();
  float az = imu.readFloatAccelZ();

  // 揺れの強さ（3軸合成）
  float magnitude = sqrt(ax * ax + ay * ay + az * az);

  Serial.print("X:"); Serial.print(ax, 2);
  Serial.print(" Y:"); Serial.print(ay, 2);
  Serial.print(" Z:"); Serial.print(az, 2);
  Serial.print(" | 強さ:"); Serial.println(magnitude, 2);

  delay(100);
}
