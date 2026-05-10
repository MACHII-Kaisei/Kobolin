// XIAO MG24 Sense: BLE stack boot sanity test.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// This does not start advertising. It only checks whether a sketch built with
// the Silabs BLE stack reaches setup() and loop().

#ifndef ARDUINO_SILABS_STACK_BLE_SILABS
  #error "Select Tools > Protocol stack > BLE (Silabs)."
#endif

#include <Arduino.h>

uint32_t lastBlinkAt = 0;
bool ledOn = false;

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  Serial.println("Kobolin BLE stack alive test");
}

void loop()
{
  const uint32_t now = millis();
  if (now - lastBlinkAt >= 500) {
    lastBlinkAt = now;
    ledOn = !ledOn;
    digitalWrite(LED_BUILTIN, ledOn ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
    Serial.println(ledOn ? "ble_stack led=on" : "ble_stack led=off");
  }
}
