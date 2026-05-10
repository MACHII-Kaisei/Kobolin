import CoreBluetooth
import Foundation

final class BLEMotorClient: NSObject, ObservableObject {
    @Published var status = "Bluetooth待機"
    @Published var connectedName = "-"

    var onLog: ((String) -> Void)?
    var onShake: ((Int) -> Void)?

    private let serviceUUID = CBUUID(string: "DE8A5AAC-A99B-C315-0C80-60D4CBB5BEEF")
    private let motorUUID = CBUUID(string: "5B026510-4088-C297-46D8-BE6C7367BEEF")
    private let shakeUUID = CBUUID(string: "5B026511-4088-C297-46D8-BE6C7367BEEF")

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var motorCharacteristic: CBCharacteristic?
    private var shakeCharacteristic: CBCharacteristic?
    private var pendingValue: Int?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func scan() {
        guard central.state == .poweredOn else {
            status = "Bluetooth未準備"
            return
        }

        status = "XIAO検索中"
        connectedName = "-"
        motorCharacteristic = nil
        shakeCharacteristic = nil
        central.scanForPeripherals(withServices: [serviceUUID], options: [
            CBCentralManagerScanOptionAllowDuplicatesKey: false
        ])
        onLog?("ble scan")
    }

    func disconnect() {
        if let peripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        self.peripheral = nil
        motorCharacteristic = nil
        shakeCharacteristic = nil
        status = "Bluetooth切断"
        connectedName = "-"
    }

    func writeMotor(_ value: Int) {
        let value = min(255, max(0, value))
        guard let peripheral, let motorCharacteristic else {
            pendingValue = value
            onLog?("ble pending M,\(value)")
            return
        }

        let command = "M,\(value)\n"
        guard let data = command.data(using: .utf8) else { return }

        let writeType: CBCharacteristicWriteType = motorCharacteristic.properties.contains(.write)
            ? .withResponse
            : .withoutResponse

        peripheral.writeValue(data, for: motorCharacteristic, type: writeType)
        onLog?("ble write \(command.trimmingCharacters(in: .whitespacesAndNewlines))")
    }
}

extension BLEMotorClient: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            status = "Bluetooth準備OK"
            scan()
        case .poweredOff:
            status = "Bluetooth OFF"
        case .unauthorized:
            status = "Bluetooth権限なし"
        case .unsupported:
            status = "Bluetooth非対応"
        default:
            status = "Bluetooth待機"
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name
            ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
            ?? "XIAO"

        self.peripheral = peripheral
        self.peripheral?.delegate = self
        status = "接続中"
        connectedName = name
        central.stopScan()
        central.connect(peripheral)
        onLog?("ble found \(name) rssi=\(RSSI)")
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = "BLE接続済み"
        connectedName = peripheral.name ?? connectedName
        peripheral.discoverServices([serviceUUID])
        onLog?("ble connected")
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        status = "BLE接続失敗"
        onLog?("ble connect failed \(error?.localizedDescription ?? "")")
        scan()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        status = "BLE切断"
        connectedName = "-"
        motorCharacteristic = nil
        shakeCharacteristic = nil
        onLog?("ble disconnected")
        scan()
    }
}

extension BLEMotorClient: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            onLog?("ble service error \(error.localizedDescription)")
            return
        }

        peripheral.services?.forEach { service in
            peripheral.discoverCharacteristics([motorUUID, shakeUUID], for: service)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        if let error {
            onLog?("ble char error \(error.localizedDescription)")
            return
        }

        service.characteristics?.forEach { characteristic in
            if characteristic.uuid == motorUUID {
                motorCharacteristic = characteristic
                onLog?("ble motor characteristic ready")
            } else if characteristic.uuid == shakeUUID {
                shakeCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
                onLog?("ble shake notification requested")
            }
        }

        if motorCharacteristic != nil {
            status = shakeCharacteristic == nil ? "BLE書込OK" : "BLE通知待ち"
        }

        if let pendingValue {
            self.pendingValue = nil
            writeMotor(pendingValue)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            onLog?("ble notify error \(error.localizedDescription)")
            return
        }

        if characteristic.uuid == shakeUUID && characteristic.isNotifying {
            status = "BLE書込/通知OK"
            onLog?("ble shake notification on")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            onLog?("ble value error \(error.localizedDescription)")
            return
        }

        guard characteristic.uuid == shakeUUID,
              let value = characteristic.value?.first else {
            return
        }

        onShake?(Int(value))
    }
}
