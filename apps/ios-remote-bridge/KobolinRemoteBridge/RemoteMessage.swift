import Foundation

struct RemoteMessage: Codable {
    let room: String
    let role: String
    let value: Int
    let sentAt: Int64
}

func currentMilliseconds() -> Int64 {
    Int64(Date().timeIntervalSince1970 * 1000)
}
