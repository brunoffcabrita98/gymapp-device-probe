import Foundation

struct ProbePacket: Codable, Equatable {
    let version: Int
    let id: String
    let sentAt: Date
    let kind: String
    let message: String
    var sessionID: String?
    var sequence: Int?
    var startedAt: Date?
    var state: String?
    var heartRate: Double?
    var measuredAt: Date?
    var completedSets: Int?

    init(kind: String, message: String, sessionID: String? = nil, sequence: Int? = nil,
         startedAt: Date? = nil, state: String? = nil, heartRate: Double? = nil,
         measuredAt: Date? = nil, completedSets: Int? = nil) {
        self.version = 1
        self.id = UUID().uuidString
        self.sentAt = Date()
        self.kind = kind
        self.message = message
        self.sessionID = sessionID
        self.sequence = sequence
        self.startedAt = startedAt
        self.state = state
        self.heartRate = heartRate
        self.measuredAt = measuredAt
        self.completedSets = completedSets
    }

    var isValid: Bool {
        guard version == 1, UUID(uuidString: id) != nil,
              ["ping", "workout"].contains(kind), message.count <= 400 else { return false }
        if kind == "ping" { return true }
        guard let sessionID, UUID(uuidString: sessionID) != nil, let sequence, sequence > 0,
              let state, ["starting", "running", "paused", "ended", "failed"].contains(state),
              startedAt != nil, let completedSets, completedSets >= 0 else { return false }
        if let heartRate, !heartRate.isFinite || heartRate <= 0 || measuredAt == nil { return false }
        return true
    }

    func supersedes(_ previous: ProbePacket?) -> Bool {
        guard isValid else { return false }
        guard let previous else { return true }
        if id == previous.id { return false }
        if kind == "workout", previous.kind == "workout" {
            if sessionID == previous.sessionID { return (sequence ?? 0) > (previous.sequence ?? 0) }
            if let date = startedAt, let oldDate = previous.startedAt { return date > oldDate }
        }
        return sentAt > previous.sentAt
    }
}
