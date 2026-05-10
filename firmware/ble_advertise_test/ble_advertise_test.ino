// XIAO MG24 Sense: minimal BLE advertising test.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// This sketch only starts an ezBLE server and blinks the built-in LED.
// It does not drive external GPIO pins.

#ifndef ARDUINO_SILABS_STACK_BLE_SILABS
  #error "Select Tools > Protocol stack > BLE (Silabs)."
#endif

#include <Arduino.h>
#include <ezBLE.h>

const char BLE_NAME[] = "KobolinBleTest";

uint32_t lastBlinkAt = 0;
bool ledOn = false;

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);

  Serial.println("Kobolin BLE advertise test");
  Serial.print("name=");
  Serial.println(BLE_NAME);

  ezBLE.beginServer(BLE_NAME);
  Serial.println("BLE server started");
}

void loop()
{
  const uint32_t now = millis();
  const uint32_t interval = ezBLE.connected() ? 120 : 700;

  if (now - lastBlinkAt >= interval) {
    lastBlinkAt = now;
    ledOn = !ledOn;
    digitalWrite(LED_BUILTIN, ledOn ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
  }

  delay(10);
}
