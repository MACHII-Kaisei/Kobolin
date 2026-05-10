// XIAO MG24 Sense: BLE system event log test.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// This logs BLE stack boot events but does not start advertising.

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
  Serial.println("Kobolin BLE event log test");
}

void loop()
{
  const uint32_t now = millis();
  if (now - lastBlinkAt >= 500) {
    lastBlinkAt = now;
    ledOn = !ledOn;
    digitalWrite(LED_BUILTIN, ledOn ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
  }
}

void sl_bt_on_event(sl_bt_msg_t* evt)
{
  switch (SL_BT_MSG_ID(evt->header)) {
    case sl_bt_evt_system_boot_id:
      Serial.println("event=system_boot");
      break;

    default:
      Serial.print("event=0x");
      Serial.println((unsigned long)SL_BT_MSG_ID(evt->header), HEX);
      break;
  }
}
