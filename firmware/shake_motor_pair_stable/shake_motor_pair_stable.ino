// XIAO MG24 Sense: bidirectional shake-to-remote-motor sketch.
// Build with FQBN:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// Upload one board with NODE_IS_SERVER = 1 and the other with 0.
// After BLE connects, both boards behave the same:
// - local IMU shake is sent to the peer
// - the local motor is driven only by the peer's shake value

#include <Arduino.h>
#include <Wire.h>
#include <ezBLE.h>
#include "LSM6DS3.h"

// Set this before uploading:
//   board A: 1
//   board B: 0
// You can edit this value, or override it from arduino-cli with:
// --build-property compiler.cpp.extra_flags="-DNODE_IS_SERVER=0"
#ifndef NODE_IS_SERVER
#define NODE_IS_SERVER 1
#endif

const char BLE_NAME[] = "KobolinShakeMotor";

// Transistor base/gate resistor connection.
const int MOTOR_PIN = D2;

const bool DEBUG_LOG = false;
const bool USE_EXTERNAL_ANTENNA = false;

const uint32_t SAMPLE_INTERVAL_MS = 50;
const uint32_t SEND_INTERVAL_MS = 150;
const uint32_t REMOTE_TIMEOUT_MS = 900;
const uint32_t STATUS_INTERVAL_MS = 1000;

const float GRAVITY_ALPHA = 0.92f;
const float SHAKE_START_G = 0.12f;
const float SHAKE_FULL_G = 1.20f;

const int REMOTE_DEADBAND = 10;
const int MOTOR_MIN_PWM = 115;

LSM6DS3 imu(I2C_MODE, 0x6A);

float gravityX = 0.0f;
float gravityY = 0.0f;
float gravityZ = 1.0f;
bool gravityReady = false;

uint8_t localShake = 0;
uint8_t remoteShake = 0;
uint32_t lastSampleAt = 0;
uint32_t lastSendAt = 0;
uint32_t lastReceivedAt = 0;
uint32_t lastStatusAt = 0;
char rxLine[16];
uint8_t rxLineLength = 0;

void setupAntennaSwitch()
{
  pinMode(PB5, OUTPUT);
  digitalWrite(PB5, HIGH);
  delay(100);

  pinMode(PB4, OUTPUT);
  digitalWrite(PB4, USE_EXTERNAL_ANTENNA ? HIGH : LOW);
}

uint8_t shakeToByte(float shakeG)
{
  if (shakeG <= SHAKE_START_G) {
    return 0;
  }

  const float normalized = (shakeG - SHAKE_START_G) / (SHAKE_FULL_G - SHAKE_START_G);
  return (uint8_t)constrain((int)(normalized * 255.0f), 0, 255);
}

uint8_t readShakeValue()
{
  const float ax = imu.readFloatAccelX();
  const float ay = imu.readFloatAccelY();
  const float az = imu.readFloatAccelZ();

  if (!gravityReady) {
    gravityX = ax;
    gravityY = ay;
    gravityZ = az;
    gravityReady = true;
  }

  gravityX = GRAVITY_ALPHA * gravityX + (1.0f - GRAVITY_ALPHA) * ax;
  gravityY = GRAVITY_ALPHA * gravityY + (1.0f - GRAVITY_ALPHA) * ay;
  gravityZ = GRAVITY_ALPHA * gravityZ + (1.0f - GRAVITY_ALPHA) * az;

  const float dx = ax - gravityX;
  const float dy = ay - gravityY;
  const float dz = az - gravityZ;
  const float shakeG = sqrtf(dx * dx + dy * dy + dz * dz);

  return shakeToByte(shakeG);
}

void handleReceivedLine()
{
  rxLine[rxLineLength] = '\0';

  if (rxLine[0] != 'S' || rxLine[1] != ',') {
    return;
  }

  const int value = constrain(atoi(&rxLine[2]), 0, 255);
  remoteShake = (uint8_t)value;
  lastReceivedAt = millis();
}

void receiveBle()
{
  while (ezBLE.available()) {
    const char c = (char)ezBLE.read();

    if (c == '\n') {
      handleReceivedLine();
      rxLineLength = 0;
    } else if (c != '\r' && rxLineLength < sizeof(rxLine) - 1) {
      rxLine[rxLineLength++] = c;
    }
  }
}

void driveMotor()
{
  uint8_t value = remoteShake;

  if (millis() - lastReceivedAt > REMOTE_TIMEOUT_MS) {
    value = 0;
    remoteShake = 0;
  }

  int pwm = 0;
  if (value > REMOTE_DEADBAND) {
    pwm = map(value, REMOTE_DEADBAND + 1, 255, MOTOR_MIN_PWM, 255);
    pwm = constrain(pwm, MOTOR_MIN_PWM, 255);
  }

  analogWrite(MOTOR_PIN, pwm);
  digitalWrite(LED_BUILTIN, pwm > 0 ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
}

void waitForBleConnection()
{
  Serial.print("BLE ");
  Serial.print(NODE_IS_SERVER ? "server" : "client");
  Serial.print(" name=");
  Serial.println(BLE_NAME);

#if NODE_IS_SERVER
  ezBLE.beginServer(BLE_NAME);
#else
  ezBLE.beginClient(BLE_NAME);
#endif

  uint32_t lastWaitingStatusAt = 0;
  while (!ezBLE.connected()) {
    const uint32_t now = millis();
    if (now - lastWaitingStatusAt >= STATUS_INTERVAL_MS) {
      lastWaitingStatusAt = now;
      Serial.print("waiting BLE as ");
      Serial.println(NODE_IS_SERVER ? "server" : "client");
    }
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
    analogWrite(MOTOR_PIN, 0);
    delay(150);
  }

  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  Serial.println("BLE connected");
}

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  pinMode(MOTOR_PIN, OUTPUT);
  analogWrite(MOTOR_PIN, 0);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  setupAntennaSwitch();

  Wire.begin();
  if (imu.begin() != 0) {
    Serial.println("IMU init failed. Use XIAO MG24 Sense or check the IMU wiring.");
    while (true) {
      digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
      delay(80);
    }
  }

  waitForBleConnection();
}

void loop()
{
  if (!ezBLE.connected()) {
    remoteShake = 0;
    driveMotor();
    waitForBleConnection();
  }

  const uint32_t now = millis();

  if (now - lastSampleAt >= SAMPLE_INTERVAL_MS) {
    lastSampleAt = now;
    localShake = readShakeValue();
  }

  if (now - lastSendAt >= SEND_INTERVAL_MS) {
    lastSendAt = now;
    ezBLE.print("S,");
    ezBLE.println(localShake);
  }

  if (DEBUG_LOG && now - lastStatusAt >= STATUS_INTERVAL_MS) {
    lastStatusAt = now;
    Serial.print("local=");
    Serial.print(localShake);
    Serial.print(" remote=");
    Serial.println(remoteShake);
  }

  receiveBle();
  driveMotor();
  delay(2);
}
