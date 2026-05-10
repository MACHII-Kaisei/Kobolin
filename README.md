# Kobolin

Kobolin is a connected okiagari-koboshi prototype. Two iPhones exchange shake values over the internet, and each iPhone relays the remote value to a nearby XIAO MG24 over BLE to drive a motor.

## Repository Layout

```text
Kobolin/
├── apps/
│   ├── ios-remote-bridge/      # iOS app: MQTT + BLE bridge
│   └── phone-internet-mvp/     # browser-only MQTT communication test
└── firmware/
    ├── phone_bridge_node/      # main XIAO MG24 BLE + IMU + motor firmware
    ├── phone_motor_receiver/   # BLE motor receiver without IMU
    ├── shake_motor_pair/       # direct XIAO-to-XIAO BLE demo
    └── *_test/                 # board, BLE, IMU, LED, and motor checks
```

## Main Demo

Use these two pieces together:

- iOS app: `apps/ios-remote-bridge`
- XIAO firmware: `firmware/phone_bridge_node`

High-level flow:

```text
XIAO A shake -> iPhone A -> MQTT -> iPhone B -> BLE -> XIAO B motor
XIAO B shake -> iPhone B -> MQTT -> iPhone A -> BLE -> XIAO A motor
```

## Hardware

- 2 x iPhone
- 2 x Seeed Studio XIAO MG24 Sense
- 2 x DC motor
- Motor driver components for low-side switching

The firmware assumes the motor control pin is `D2`.

## Build Notes

- Open `apps/ios-remote-bridge/KobolinRemoteBridge.xcodeproj` in Xcode and select your signing team.
- Build XIAO sketches with `arduino-cli` and the Silicon Labs XIAO MG24 board package.
- Select `Tools > Protocol stack > BLE (Silabs)` or use the FQBN option shown in the firmware READMEs.

## Communication

- iPhone to iPhone: MQTT over TLS using a public broker for MVP testing.
- iPhone to XIAO: BLE GATT.
- Main BLE service: `DE8A5AAC-A99B-C315-0C80-60D4CBB5BEEF`
- Motor write characteristic: `5B026510-4088-C297-46D8-BE6C7367BEEF`
- Shake notify characteristic: `5B026511-4088-C297-46D8-BE6C7367BEEF`

Public MQTT brokers are for demos and tests only. Use a dedicated broker or realtime backend for a more reliable deployment.
