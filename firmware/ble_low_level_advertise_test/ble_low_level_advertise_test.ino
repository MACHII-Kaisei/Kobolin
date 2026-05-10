// XIAO MG24 Sense: low-level BLE advertising test.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// This avoids ezBLE and only starts a connectable BLE advertisement.
// It does not drive external GPIO pins.

#ifndef ARDUINO_SILABS_STACK_BLE_SILABS
  #error "Select Tools > Protocol stack > BLE (Silabs)."
#endif

#include <Arduino.h>

const uint8_t BLE_NAME[] = "KobolinLowBle";

static uint8_t advertisingSetHandle = 0xff;
uint32_t lastBlinkAt = 0;
bool ledOn = false;
bool bleConnected = false;

static void setupAntennaSwitch()
{
  pinMode(PB5, OUTPUT);
  digitalWrite(PB5, HIGH);
  delay(100);

  pinMode(PB4, OUTPUT);
  digitalWrite(PB4, LOW);
}

static void printStatus(const char* label, sl_status_t sc)
{
  Serial.print(label);
  Serial.print(" 0x");
  Serial.println((int)sc, HEX);
}

static void initGattDb()
{
  uint16_t gattdbSessionId = 0;
  uint16_t genericAccessServiceHandle = 0;
  uint16_t nameCharacteristicHandle = 0;

  sl_status_t sc = sl_bt_gattdb_new_session(&gattdbSessionId);
  if (sc != SL_STATUS_OK) {
    printStatus("gattdb_new_session failed", sc);
    return;
  }

  const uint8_t genericAccessServiceUuid[] = { 0x00, 0x18 };
  sc = sl_bt_gattdb_add_service(
    gattdbSessionId,
    sl_bt_gattdb_primary_service,
    SL_BT_GATTDB_ADVERTISED_SERVICE,
    sizeof(genericAccessServiceUuid),
    genericAccessServiceUuid,
    &genericAccessServiceHandle);
  if (sc != SL_STATUS_OK) {
    printStatus("add generic access failed", sc);
    return;
  }

  const sl_bt_uuid_16_t deviceNameCharacteristicUuid = { .data = { 0x00, 0x2A } };
  sc = sl_bt_gattdb_add_uuid16_characteristic(
    gattdbSessionId,
    genericAccessServiceHandle,
    SL_BT_GATTDB_CHARACTERISTIC_READ,
    0x00,
    0x00,
    deviceNameCharacteristicUuid,
    sl_bt_gattdb_fixed_length_value,
    sizeof(BLE_NAME) - 1,
    sizeof(BLE_NAME) - 1,
    BLE_NAME,
    &nameCharacteristicHandle);
  if (sc != SL_STATUS_OK) {
    printStatus("add name characteristic failed", sc);
    return;
  }

  sc = sl_bt_gattdb_start_service(gattdbSessionId, genericAccessServiceHandle);
  if (sc != SL_STATUS_OK) {
    printStatus("start generic access failed", sc);
    return;
  }

  sc = sl_bt_gattdb_commit(gattdbSessionId);
  if (sc != SL_STATUS_OK) {
    printStatus("gattdb_commit failed", sc);
    return;
  }

  Serial.println("GATT DB ready");
}

static void startAdvertising()
{
  sl_status_t sc;

  if (advertisingSetHandle == 0xff) {
    sc = sl_bt_advertiser_create_set(&advertisingSetHandle);
    if (sc != SL_STATUS_OK) {
      printStatus("create advertiser failed", sc);
      return;
    }

    sc = sl_bt_advertiser_set_timing(advertisingSetHandle, 160, 160, 0, 0);
    if (sc != SL_STATUS_OK) {
      printStatus("set advertiser timing failed", sc);
      return;
    }
  }

  sc = sl_bt_legacy_advertiser_generate_data(advertisingSetHandle, sl_bt_advertiser_general_discoverable);
  if (sc != SL_STATUS_OK) {
    printStatus("generate advertising data failed", sc);
    return;
  }

  sc = sl_bt_legacy_advertiser_start(advertisingSetHandle, sl_bt_advertiser_connectable_scannable);
  if (sc != SL_STATUS_OK) {
    printStatus("start advertising failed", sc);
    return;
  }

  Serial.print("BLE advertising name=");
  Serial.println((const char*)BLE_NAME);
}

void setup()
{
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  setupAntennaSwitch();
  Serial.println("Kobolin low-level BLE advertise test");
}

void loop()
{
  const uint32_t now = millis();
  const uint32_t interval = bleConnected ? 120 : 700;

  if (now - lastBlinkAt >= interval) {
    lastBlinkAt = now;
    ledOn = !ledOn;
    digitalWrite(LED_BUILTIN, ledOn ? LED_BUILTIN_ACTIVE : LED_BUILTIN_INACTIVE);
  }
}

void sl_bt_on_event(sl_bt_msg_t* evt)
{
  switch (SL_BT_MSG_ID(evt->header)) {
    case sl_bt_evt_system_boot_id:
      Serial.println("BLE system boot");
      initGattDb();
      startAdvertising();
      break;

    case sl_bt_evt_connection_opened_id:
      bleConnected = true;
      Serial.println("BLE connected");
      break;

    case sl_bt_evt_connection_closed_id:
      bleConnected = false;
      Serial.println("BLE disconnected");
      startAdvertising();
      break;

    default:
      break;
  }
}
