// XIAO MG24 Sense: board alive test.
// This sketch only blinks the built-in LED and prints a boot message.
// It does not drive external GPIO pins.

#include <Arduino.h>

uint32_t lastBlinkAt = 0;
bool ledOn = false;

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  Serial.println("Kobolin board alive test");
}

void loop()
{
  const uint32_t now = millis();
  if (now - lastBlinkAt >= 500) {
    lastBlinkAt = now;
    ledOn = !ledOn;
    digitalWrite(LED_BUILTIN, ledOn ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
    Serial.println(ledOn ? "led=on" : "led=off");
  }
}
