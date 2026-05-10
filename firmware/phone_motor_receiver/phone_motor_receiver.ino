// XIAO MG24 Sense: BLE motor receiver for smartphone bridge MVE.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// A smartphone writes ASCII commands to the ezBLE data characteristic:
//   M,0\n    stop
//   M,180\n  run motor with PWM 180
//
// ezBLE service UUID:
//   de8a5aac-a99b-c315-0c80-60d4cbb5beef
// ezBLE data characteristic UUID:
//   5b026510-4088-c297-46d8-be6c7367beef

#include <Arduino.h>
#include <ezBLE.h>

#ifndef NODE_NAME
#define NODE_NAME "KobolinMotor"
#endif

const char BLE_NAME[] = NODE_NAME;

const int MOTOR_PIN = D2;
const bool USE_EXTERNAL_ANTENNA = false;

const uint32_t COMMAND_TIMEOUT_MS = 900;
const int MOTOR_MIN_PWM = 115;

uint8_t motorCommand = 0;
uint32_t lastCommandAt = 0;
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

void handleCommand()
{
  rxLine[rxLineLength] = '\0';

  if (rxLine[0] != 'M' || rxLine[1] != ',') {
    return;
  }

  const int value = constrain(atoi(&rxLine[2]), 0, 255);
  motorCommand = (uint8_t)value;
  lastCommandAt = millis();

  Serial.print("motor=");
  Serial.println(motorCommand);
}

void receiveBle()
{
  while (ezBLE.available()) {
    const char c = (char)ezBLE.read();

    if (c == '\n') {
      handleCommand();
      rxLineLength = 0;
    } else if (c != '\r' && rxLineLength < sizeof(rxLine) - 1) {
      rxLine[rxLineLength++] = c;
    }
  }
}

void driveMotor()
{
  uint8_t value = motorCommand;

  if (millis() - lastCommandAt > COMMAND_TIMEOUT_MS) {
    value = 0;
    motorCommand = 0;
  }

  int pwm = 0;
  if (value > 0) {
    pwm = map(value, 1, 255, MOTOR_MIN_PWM, 255);
    pwm = constrain(pwm, MOTOR_MIN_PWM, 255);
  }

  analogWrite(MOTOR_PIN, pwm);
  digitalWrite(LED_BUILTIN, pwm > 0 ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
}

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  pinMode(MOTOR_PIN, OUTPUT);
  analogWrite(MOTOR_PIN, 0);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  setupAntennaSwitch();

  Serial.print("BLE motor receiver name=");
  Serial.println(BLE_NAME);
  ezBLE.beginServer(BLE_NAME);
}

void loop()
{
  receiveBle();
  driveMotor();
  delay(5);
}
