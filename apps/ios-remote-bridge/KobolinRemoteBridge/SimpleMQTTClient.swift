import Foundation
import Network

final class SimpleMQTTClient {
    enum State {
        case disconnected
        case connecting
        case connected
    }

    var onStateChange: ((State) -> Void)?
    var onMessage: ((String, Data) -> Void)?
    var onLog: ((String) -> Void)?

    private let host: NWEndpoint.Host
    private let port: NWEndpoint.Port
    private let clientId: String
    private var connection: NWConnection?
    private var buffer = Data()
    private var nextPacketId: UInt16 = 1
    private var pingTimer: Timer?
    private(set) var state: State = .disconnected

    var isConnected: Bool {
        state == .connected
    }

    init(host: String = "broker.emqx.io", port: UInt16 = 8883, clientId: String) {
        self.host = NWEndpoint.Host(host)
        self.port = NWEndpoint.Port(rawValue: port)!
        self.clientId = clientId
    }

    func connect() {
        disconnect()
        setState(.connecting)

        let parameters: NWParameters = port.rawValue == 8883 ? .tls : .tcp
        let connection = NWConnection(host: host, port: port, using: parameters)
        self.connection = connection

        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            DispatchQueue.main.async {
                switch state {
                case .ready:
                    self.onLog?("mqtt tcp ready")
                    self.sendConnect()
                    self.receiveLoop()
                case .failed(let error):
                    self.onLog?("mqtt failed \(error.localizedDescription)")
                    self.setState(.disconnected)
                case .cancelled:
                    self.setState(.disconnected)
                default:
                    break
                }
            }
        }

        connection.start(queue: .global(qos: .userInitiated))
    }

    func disconnect() {
        pingTimer?.invalidate()
        pingTimer = nil
        connection?.cancel()
        connection = nil
        buffer.removeAll()
        setState(.disconnected)
    }

    func subscribe(_ topic: String) {
        guard isConnected else {
            onLog?("mqtt subscribe skipped: not connected")
            return
        }

        let packetId = makePacketId()
        var payload = Data()
        payload.appendUInt16(packetId)
        payload.appendMQTTString(topic)
        payload.append(0)

        sendFixedHeader(typeAndFlags: 0x82, payload: payload)
        onLog?("mqtt subscribe \(topic)")
    }

    @discardableResult
    func publish(topic: String, payload: Data) -> Bool {
        guard isConnected else {
            onLog?("mqtt publish skipped: not connected")
            return false
        }

        var body = Data()
        body.appendMQTTString(topic)
        body.append(payload)
        sendFixedHeader(typeAndFlags: 0x30, payload: body)
        onLog?("mqtt publish \(topic)")
        return true
    }

    private func sendConnect() {
        var payload = Data()
        payload.appendMQTTString("MQTT")
        payload.append(4)
        payload.append(0x02)
        payload.appendUInt16(30)
        payload.appendMQTTString(clientId)

        sendFixedHeader(typeAndFlags: 0x10, payload: payload)
        onLog?("mqtt connect")
    }

    private func sendPing() {
        if isConnected {
            send(Data([0xC0, 0x00]))
        }
    }

    private func sendFixedHeader(typeAndFlags: UInt8, payload: Data) {
        var packet = Data([typeAndFlags])
        packet.append(encodeRemainingLength(payload.count))
        packet.append(payload)
        send(packet)
    }

    private func send(_ data: Data) {
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            if let error {
                DispatchQueue.main.async {
                    self?.onLog?("mqtt send error \(error.localizedDescription)")
                }
            }
        })
    }

    private func receiveLoop() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            guard let self else { return }

            DispatchQueue.main.async {
                if let data, !data.isEmpty {
                    self.buffer.append(data)
                    self.parseBuffer()
                }

                if let error {
                    self.onLog?("mqtt receive error \(error.localizedDescription)")
                    self.setState(.disconnected)
                    return
                }

                if isComplete {
                    self.setState(.disconnected)
                    return
                }

                self.receiveLoop()
            }
        }
    }

    private func parseBuffer() {
        while true {
            guard buffer.count >= 2 else { return }

            let typeAndFlags = buffer[0]
            var multiplier = 1
            var value = 0
            var index = 1
            var encodedByte: UInt8 = 0

            repeat {
                guard index < buffer.count else { return }
                encodedByte = buffer[index]
                value += Int(encodedByte & 127) * multiplier
                multiplier *= 128
                index += 1
            } while (encodedByte & 128) != 0

            let headerLength = index
            let packetLength = headerLength + value
            guard buffer.count >= packetLength else { return }

            let body = buffer.subdata(in: headerLength..<packetLength)
            buffer.removeSubrange(0..<packetLength)
            handlePacket(typeAndFlags: typeAndFlags, body: body)
        }
    }

    private func handlePacket(typeAndFlags: UInt8, body: Data) {
        let packetType = typeAndFlags >> 4

        switch packetType {
        case 2:
            if body.count >= 2 && body[1] == 0 {
                setState(.connected)
                onLog?("mqtt connected")
                startPingTimer()
            } else {
                onLog?("mqtt connack rejected")
            }
        case 3:
            parsePublish(body)
        case 9:
            onLog?("mqtt subscribed")
        case 13:
            break
        default:
            break
        }
    }

    private func parsePublish(_ body: Data) {
        guard body.count >= 2 else { return }
        let topicLength = Int(body.readUInt16(at: 0))
        guard body.count >= 2 + topicLength else { return }

        let topicData = body.subdata(in: 2..<(2 + topicLength))
        let payload = body.subdata(in: (2 + topicLength)..<body.count)

        guard let topic = String(data: topicData, encoding: .utf8) else { return }
        onMessage?(topic, payload)
    }

    private func makePacketId() -> UInt16 {
        let packetId = nextPacketId
        nextPacketId = nextPacketId == UInt16.max ? 1 : nextPacketId + 1
        return packetId
    }

    private func startPingTimer() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.sendPing()
        }
    }

    private func setState(_ nextState: State) {
        state = nextState
        onStateChange?(nextState)
        if nextState != .connected {
            pingTimer?.invalidate()
            pingTimer = nil
        }
    }
}

private func encodeRemainingLength(_ length: Int) -> Data {
    var value = length
    var result = Data()

    repeat {
        var encodedByte = UInt8(value % 128)
        value /= 128
        if value > 0 {
            encodedByte |= 128
        }
        result.append(encodedByte)
    } while value > 0

    return result
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8(value & 0xFF))
    }

    mutating func appendMQTTString(_ value: String) {
        let data = Data(value.utf8)
        appendUInt16(UInt16(data.count))
        append(data)
    }

    func readUInt16(at index: Int) -> UInt16 {
        (UInt16(self[index]) << 8) | UInt16(self[index + 1])
    }
}
