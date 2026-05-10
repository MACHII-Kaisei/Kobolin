// XIAO MG24 Sense: smartphone bridge node.
// Build with:
// SiliconLabs:silabs:xiao_mg24:protocol_stack=ble_silabs
//
// BLE service:
//   de8a5aac-a99b-c315-0c80-60d4cbb5beef
// Characteristics:
//   motor write: 5b026510-4088-c297-46d8-be6c7367beef  ASCII "M,<0-255>\n"
//   shake notify: 5b026511-4088-c297-46d8-be6c7367beef one byte 0-255
//
// Motor behavior:
// A high-speed DC motor becomes buzzy if PWM is held continuously. This sketch
// turns each remote shake burst into a single fixed kick, then ignores self-made
// IMU vibration while the body settles.

#ifndef ARDUINO_SILABS_STACK_BLE_SILABS
  #error "Select Tools > Protocol stack > BLE (Silabs)."
#endif

#include <Arduino.h>
#include <Wire.h>
#include "LSM6DS3.h"

#ifndef NODE_NAME
#define NODE_NAME "KobolinMotor"
#endif

const uint8_t ADVERTISED_NAME[] = NODE_NAME;
const int MOTOR_PIN = D2;
const bool USE_EXTERNAL_ANTENNA = false;

const uint32_t SAMPLE_INTERVAL_MS = 50;
const uint32_t NOTIFY_INTERVAL_MS = 150;
const uint32_t COMMAND_TIMEOUT_MS = 900;

const float GRAVITY_ALPHA = 0.92f;
const float SHAKE_START_G = 0.12f;
const float SHAKE_FULL_G = 1.20f;

const int KICK_DEADBAND = 35;
const int KICK_PWM = 230;
const uint32_t KICK_ON_MS = 22;
const uint32_t KICK_REARM_QUIET_MS = 1200;
const uint32_t KICK_LOCKOUT_MS = 2200;
const uint32_t SELF_SHAKE_MUTE_MS = 2600;

LSM6DS3 imu(I2C_MODE, 0x6A);

static uint16_t bridge_service_handle = 0;
static uint16_t motor_characteristic_handle = 0;
static uint16_t shake_characteristic_handle = 0;
static uint8_t advertising_set_handle = 0xff;
static uint8_t connection_handle = 0xff;
static bool shake_notifications_enabled = false;

float gravityX = 0.0f;
float gravityY = 0.0f;
float gravityZ = 1.0f;
bool gravityReady = false;

uint8_t localShake = 0;
uint8_t motorCommand = 0;
uint32_t lastSampleAt = 0;
uint32_t lastNotifyAt = 0;
uint32_t lastCommandAt = 0;
uint32_t kickUntil = 0;
uint32_t lastKickAt = 0;
uint32_t commandQuietSince = 0;
uint32_t selfShakeMutedUntil = 0;
bool kickArmed = true;

static void setup_antenna_switch();
static void ble_initialize_gatt_db();
static void ble_start_advertising();
static void handle_motor_write(sl_bt_evt_gatt_server_attribute_value_t* data);
static void notify_shake();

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

void driveMotor()
{
  const uint32_t now = millis();
  uint8_t value = motorCommand;

  if (now - lastCommandAt > COMMAND_TIMEOUT_MS) {
    value = 0;
    motorCommand = 0;
  }

  int pwm = 0;
  if (value > KICK_DEADBAND) {
    commandQuietSince = 0;

    if (kickArmed && (lastKickAt == 0 || now - lastKickAt >= KICK_LOCKOUT_MS)) {
      kickUntil = now + KICK_ON_MS;
      lastKickAt = now;
      selfShakeMutedUntil = now + SELF_SHAKE_MUTE_MS;
      kickArmed = false;
    }

    if (now < kickUntil) {
      pwm = KICK_PWM;
    }
  } else {
    if (commandQuietSince == 0) {
      commandQuietSince = now;
    }

    if (now - commandQuietSince >= KICK_REARM_QUIET_MS && (lastKickAt == 0 || now - lastKickAt >= KICK_LOCKOUT_MS)) {
      kickArmed = true;
    }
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

  setup_antenna_switch();
  Wire.begin();

  if (imu.begin() != 0) {
    Serial.println("IMU init failed");
  } else {
    Serial.println("IMU init OK");
  }
}

void loop()
{
  const uint32_t now = millis();

  if (now - lastSampleAt >= SAMPLE_INTERVAL_MS) {
    lastSampleAt = now;
    const uint8_t measuredShake = readShakeValue();
    localShake = now < selfShakeMutedUntil ? 0 : measuredShake;
  }

  if (shake_notifications_enabled && now - lastNotifyAt >= NOTIFY_INTERVAL_MS) {
    lastNotifyAt = now;
    notify_shake();
  }

  driveMotor();
  delay(2);
}

void sl_bt_on_event(sl_bt_msg_t* evt)
{
  switch (SL_BT_MSG_ID(evt->header)) {
    case sl_bt_evt_system_boot_id:
      Serial.print("BLE bridge node name=");
      Serial.println((const char*)ADVERTISED_NAME);
      ble_initialize_gatt_db();
      ble_start_advertising();
      break;

    case sl_bt_evt_connection_opened_id:
      connection_handle = evt->data.evt_connection_opened.connection;
      Serial.println("BLE connected");
      break;

    case sl_bt_evt_connection_closed_id:
      connection_handle = 0xff;
      shake_notifications_enabled = false;
      motorCommand = 0;
      kickUntil = 0;
      lastKickAt = 0;
      commandQuietSince = 0;
      selfShakeMutedUntil = 0;
      kickArmed = true;
      driveMotor();
      Serial.println("BLE disconnected");
      ble_start_advertising();
      break;

    case sl_bt_evt_gatt_server_attribute_value_id:
      if (evt->data.evt_gatt_server_attribute_value.attribute == motor_characteristic_handle) {
        handle_motor_write(&evt->data.evt_gatt_server_attribute_value);
      }
      break;

    case sl_bt_evt_gatt_server_characteristic_status_id:
      if (evt->data.evt_gatt_server_characteristic_status.characteristic == shake_characteristic_handle
          && evt->data.evt_gatt_server_characteristic_status.status_flags == sl_bt_gatt_server_client_config) {
        shake_notifications_enabled = evt->data.evt_gatt_server_characteristic_status.client_config_flags != sl_bt_gatt_disable;
        connection_handle = evt->data.evt_gatt_server_characteristic_status.connection;
        Serial.print("shake notify=");
        Serial.println(shake_notifications_enabled ? "on" : "off");
      }
      break;

    default:
      break;
  }
}

static void setup_antenna_switch()
{
  pinMode(PB5, OUTPUT);
  digitalWrite(PB5, HIGH);
  delay(100);

  pinMode(PB4, OUTPUT);
  digitalWrite(PB4, USE_EXTERNAL_ANTENNA ? HIGH : LOW);
}

static void handle_motor_write(sl_bt_evt_gatt_server_attribute_value_t* data)
{
  char command[17];
  const uint8_t len = min((uint8_t)(sizeof(command) - 1), data->value.len);
  memcpy(command, data->value.data, len);
  command[len] = '\0';

  int value = 0;
  if (command[0] == 'M' && command[1] == ',') {
    value = atoi(&command[2]);
  } else if (len == 1) {
    value = (uint8_t)command[0];
  } else {
    return;
  }

  motorCommand = (uint8_t)constrain(value, 0, 255);
  lastCommandAt = millis();

  Serial.print("motor=");
  Serial.println(motorCommand);
}

static void notify_shake()
{
  if (connection_handle == 0xff) {
    return;
  }

  sl_status_t sc = sl_bt_gatt_server_send_notification(
    connection_handle,
    shake_characteristic_handle,
    sizeof(localShake),
    &localShake);

  if (sc != SL_STATUS_OK) {
    Serial.print("shake notify failed 0x");
    Serial.println((int)sc, HEX);
  }
}

static void ble_start_advertising()
{
  sl_status_t sc;

  if (advertising_set_handle == 0xff) {
    sc = sl_bt_advertiser_create_set(&advertising_set_handle);
    app_assert_status(sc);

    sc = sl_bt_advertiser_set_timing(advertising_set_handle, 160, 160, 0, 0);
    app_assert_status(sc);
  }

  sc = sl_bt_legacy_advertiser_generate_data(advertising_set_handle, sl_bt_advertiser_general_discoverable);
  app_assert_status(sc);

  sc = sl_bt_legacy_advertiser_start(advertising_set_handle, sl_bt_advertiser_connectable_scannable);
  app_assert_status(sc);

  Serial.println("BLE advertising");
}

static void ble_initialize_gatt_db()
{
  static uint16_t gattdb_session_id;
  static uint16_t generic_access_service_handle;
  static uint16_t name_characteristic_handle;
  sl_status_t sc;

  sc = sl_bt_gattdb_new_session(&gattdb_session_id);
  app_assert_status(sc);

  const uint8_t generic_access_service_uuid[] = { 0x00, 0x18 };
  sc = sl_bt_gattdb_add_service(gattdb_session_id,
                                sl_bt_gattdb_primary_service,
                                SL_BT_GATTDB_ADVERTISED_SERVICE,
                                sizeof(generic_access_service_uuid),
                                generic_access_service_uuid,
                                &generic_access_service_handle);
  app_assert_status(sc);

  const sl_bt_uuid_16_t device_name_characteristic_uuid = { .data = { 0x00, 0x2A } };
  sc = sl_bt_gattdb_add_uuid16_characteristic(gattdb_session_id,
                                              generic_access_service_handle,
                                              SL_BT_GATTDB_CHARACTERISTIC_READ,
                                              0x00,
                                              0x00,
                                              device_name_characteristic_uuid,
                                              sl_bt_gattdb_fixed_length_value,
                                              sizeof(ADVERTISED_NAME) - 1,
                                              sizeof(ADVERTISED_NAME) - 1,
                                              ADVERTISED_NAME,
                                              &name_characteristic_handle);
  app_assert_status(sc);

  sc = sl_bt_gattdb_start_service(gattdb_session_id, generic_access_service_handle);
  app_assert_status(sc);

  const uuid_128 bridge_service_uuid = {
    .data = { 0xef, 0xbe, 0xb5, 0xcb, 0xd4, 0x60, 0x80, 0x0c, 0x15, 0xc3, 0x9b, 0xa9, 0xac, 0x5a, 0x8a, 0xde }
  };
  sc = sl_bt_gattdb_add_service(gattdb_session_id,
                                sl_bt_gattdb_primary_service,
                                SL_BT_GATTDB_ADVERTISED_SERVICE,
                                sizeof(bridge_service_uuid),
                                bridge_service_uuid.data,
                                &bridge_service_handle);
  app_assert_status(sc);

  const uuid_128 motor_characteristic_uuid = {
    .data = { 0xef, 0xbe, 0x67, 0x73, 0x6c, 0xbe, 0xd8, 0x46, 0x97, 0xc2, 0x88, 0x40, 0x10, 0x65, 0x02, 0x5b }
  };
  uint8_t motor_init_value = 0;
  sc = sl_bt_gattdb_add_uuid128_characteristic(gattdb_session_id,
                                               bridge_service_handle,
                                               SL_BT_GATTDB_CHARACTERISTIC_READ | SL_BT_GATTDB_CHARACTERISTIC_WRITE,
                                               0x00,
                                               0x00,
                                               motor_characteristic_uuid,
                                               sl_bt_gattdb_variable_length_value,
                                               16,
                                               sizeof(motor_init_value),
                                               &motor_init_value,
                                               &motor_characteristic_handle);
  app_assert_status(sc);

  const uuid_128 shake_characteristic_uuid = {
    .data = { 0xef, 0xbe, 0x67, 0x73, 0x6c, 0xbe, 0xd8, 0x46, 0x97, 0xc2, 0x88, 0x40, 0x11, 0x65, 0x02, 0x5b }
  };
  uint8_t shake_init_value = 0;
  sc = sl_bt_gattdb_add_uuid128_characteristic(gattdb_session_id,
                                               bridge_service_handle,
                                               SL_BT_GATTDB_CHARACTERISTIC_READ | SL_BT_GATTDB_CHARACTERISTIC_NOTIFY,
                                               0x00,
                                               0x00,
                                               shake_characteristic_uuid,
                                               sl_bt_gattdb_fixed_length_value,
                                               1,
                                               sizeof(shake_init_value),
                                               &shake_init_value,
                                               &shake_characteristic_handle);
  app_assert_status(sc);

  sc = sl_bt_gattdb_start_service(gattdb_session_id, bridge_service_handle);
  app_assert_status(sc);

  sc = sl_bt_gattdb_commit(gattdb_session_id);
  app_assert_status(sc);
}
