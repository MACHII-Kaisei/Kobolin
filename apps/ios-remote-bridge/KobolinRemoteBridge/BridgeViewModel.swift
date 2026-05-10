import Foundation

struct ShakeRecord: Identifiable {
    let id = UUID()
    let date: Date
    let message: String
}

@MainActor
final class BridgeViewModel: ObservableObject {
    @Published var room = "room-demo"
    @Published var role = "A"
    @Published var localValue: Double = 0
    @Published var localShake = 0
    @Published var remoteValue: Int = 0
    @Published var latencyText = "-"
    @Published var mqttStatus = "未接続"
    @Published var logText = ""
    @Published var remoteShakeRecords: [ShakeRecord] = []

    let ble = BLEMotorClient()

    private var mqtt: SimpleMQTTClient?
    private var lastShakeSentAt: Int64 = 0
    private var lastRemoteRecordAt: Int64 = 0
    private var suppressLocalShakeUntil: Int64 = 0
    private var lastSuppressedShakeLogAt: Int64 = 0
    private var wasShaking = false
    private var tapShakeTask: Task<Void, Never>?

    init() {
        room = sanitizeRoom(UserDefaults.standard.string(forKey: "kobolin.room") ?? "room-demo")
        let storedRole = UserDefaults.standard.string(forKey: "kobolin.role") ?? "A"
        role = storedRole == "B" ? "B" : "A"
        ble.onLog = { [weak self] message in
            Task { @MainActor in self?.appendLog(message) }
        }
        ble.onShake = { [weak self] value in
            Task { @MainActor in self?.handleLocalShake(value) }
        }
    }

    var sendTopic: String {
        "kobolin/remote-link/\(room)/\(role)"
    }

    var listenTopic: String {
        "kobolin/remote-link/\(room)/+"
    }

    func start() {
        room = sanitizeRoom(room)
        saveSettings()
        connectMQTT()
        ble.scan()
    }

    func stop() {
        tapShakeTask?.cancel()
        tapShakeTask = nil
        mqtt?.disconnect()
        mqtt = nil
        ble.disconnect()
    }

    func setRole(_ nextRole: String) {
        role = nextRole == "B" ? "B" : "A"
        saveSettings()
        connectMQTT()
    }

    func applyRoom() {
        room = sanitizeRoom(room)
        saveSettings()
        connectMQTT()
    }

    func newRoom() {
        room = "room-" + String(UUID().uuidString.prefix(6)).lowercased()
        saveSettings()
        connectMQTT()
    }

    func sendCurrentValue() {
        sendValue(Int(localValue.rounded()))
    }

    func sendZero() {
        tapShakeTask?.cancel()
        tapShakeTask = nil
        localValue = 0
        sendValue(0)
    }

    func testLocalMotor() {
        suppressLocalShakeFromMotor(value: Int(localValue.rounded()), now: currentMilliseconds())
        ble.writeMotor(Int(localValue.rounded()))
    }

    func sendTapShake() {
        tapShakeTask?.cancel()

        tapShakeTask = Task { @MainActor in
            let motorValue = 220
            let pulseDuration: UInt64 = 350_000_000

            localValue = Double(motorValue)
            sendValue(motorValue)

            try? await Task.sleep(nanoseconds: pulseDuration)
            guard !Task.isCancelled else { return }

            localValue = 0
            sendValue(0)
        }
    }

    private func handleLocalShake(_ value: Int) {
        localShake = value

        let now = currentMilliseconds()
        let isShaking = value > 8

        if now < suppressLocalShakeUntil {
            wasShaking = false
            if isShaking, now - lastSuppressedShakeLogAt >= 600 {
                lastSuppressedShakeLogAt = now
                appendLog("local shake suppressed: motor feedback \(value)")
            }
            return
        }

        if !isShaking {
            guard wasShaking, now - lastShakeSentAt >= 120 else {
                return
            }

            wasShaking = false
            lastShakeSentAt = now
            localValue = 0
            sendValue(0)
            return
        }

        guard now - lastShakeSentAt >= 120 else {
            return
        }

        wasShaking = true
        lastShakeSentAt = now

        localValue = Double(value)
        sendValue(value)
    }

    private func connectMQTT() {
        mqtt?.disconnect()

        let clientId = "kobolin-\(role)-\(UUID().uuidString)"
        let mqtt = SimpleMQTTClient(clientId: clientId)
        self.mqtt = mqtt
        mqttStatus = "接続中"
        appendLog("mqtt connecting")

        mqtt.onStateChange = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .disconnected:
                    self?.mqttStatus = "切断"
                case .connecting:
                    self?.mqttStatus = "接続中"
                case .connected:
                    self?.mqttStatus = "接続済"
                    if let topic = self?.listenTopic {
                        self?.mqtt?.subscribe(topic)
                    }
                }
            }
        }

        mqtt.onLog = { [weak self] message in
            Task { @MainActor in self?.appendLog(message) }
        }

        mqtt.onMessage = { [weak self] topic, data in
            Task { @MainActor in self?.handleMessage(topic: topic, data: data) }
        }

        mqtt.connect()
    }

    private func sendValue(_ value: Int) {
        guard let mqtt else {
            appendLog("send skipped: mqtt nil")
            return
        }

        guard mqtt.isConnected else {
            appendLog("send skipped: mqtt not connected")
            return
        }

        let value = min(255, max(0, value))
        let message = RemoteMessage(room: room, role: role, value: value, sentAt: currentMilliseconds())

        do {
            let data = try JSONEncoder().encode(message)
            if mqtt.publish(topic: sendTopic, payload: data) {
                appendLog("send \(role): \(value)")
            }
        } catch {
            appendLog("send encode error")
        }
    }

    private func handleMessage(topic: String, data: Data) {
        do {
            let message = try JSONDecoder().decode(RemoteMessage.self, from: data)
            appendLog("raw \(topic)")

            guard message.room == room else {
                appendLog("ignored room \(message.room)")
                return
            }

            guard message.role != role else {
                appendLog("ignored self \(message.role)")
                return
            }

            let now = currentMilliseconds()
            remoteValue = message.value
            let latency = max(0, now - message.sentAt)
            latencyText = "\(latency)ms"
            appendLog("receive \(message.role): \(message.value) \(latencyText)")
            recordRemoteShakeIfNeeded(value: message.value, now: now)
            suppressLocalShakeFromMotor(value: message.value, now: now)
            ble.writeMotor(message.value)
        } catch {
            appendLog("decode error")
        }
    }

    private func suppressLocalShakeFromMotor(value: Int, now: Int64) {
        guard value > 8 else {
            return
        }

        let suppressionDuration: Int64 = 900
        suppressLocalShakeUntil = max(suppressLocalShakeUntil, now + suppressionDuration)
    }

    private func saveSettings() {
        UserDefaults.standard.set(room, forKey: "kobolin.room")
        UserDefaults.standard.set(role, forKey: "kobolin.role")
    }

    private func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let line = "[\(formatter.string(from: Date()))] \(message)"
        logText = "\(line)\n\(logText)"
        if logText.count > 4000 {
            logText = String(logText.prefix(4000))
        }
    }

    private func recordRemoteShakeIfNeeded(value: Int, now: Int64) {
        guard value > 8, now - lastRemoteRecordAt >= 900 else {
            return
        }

        lastRemoteRecordAt = now

        let record = ShakeRecord(date: Date(), message: "相手が揺らしました")
        remoteShakeRecords.insert(record, at: 0)

        if remoteShakeRecords.count > 6 {
            remoteShakeRecords = Array(remoteShakeRecords.prefix(6))
        }
    }

    private func sanitizeRoom(_ value: String) -> String {
        let allowed = value.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return allowed.isEmpty ? "room-demo" : String(allowed.prefix(32))
    }
}
