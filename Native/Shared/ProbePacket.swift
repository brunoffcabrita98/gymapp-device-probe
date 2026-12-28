import Foundation

struct ProbePacket: Codable, Equatable {
    let version: Int
    let id: String
    let sentAt: Date
    let kind: String
    let message: String
    var sessionID: String?
    var sequence: Int64?
    var startedAt: Date?
    var state: String?
    var heartRate: Double?
    var measuredAt: Date?
    var completedSets: Int?
    var workoutID: String?
    var action: String?
    var averageBpm: Double?
    var maxBpm: Double?
    var activeEnergyKcal: Double?
    var elapsedSeconds: Double?

    init(kind: String, message: String, sessionID: String? = nil, sequence: Int64? = nil,
         startedAt: Date? = nil, state: String? = nil, heartRate: Double? = nil,
         measuredAt: Date? = nil, completedSets: Int? = nil, workoutID: String? = nil,
         action: String? = nil, averageBpm: Double? = nil, maxBpm: Double? = nil,
         activeEnergyKcal: Double? = nil, elapsedSeconds: Double? = nil) {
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
        self.workoutID = workoutID
        self.action = action
        self.averageBpm = averageBpm
        self.maxBpm = maxBpm
        self.activeEnergyKcal = activeEnergyKcal
        self.elapsedSeconds = elapsedSeconds
    }

    var isValid: Bool {
        guard version == 1, UUID(uuidString: id) != nil,
              ["ping", "workout", "command"].contains(kind), message.count <= 400,
              sentAt.timeIntervalSince1970.isFinite else { return false }
        if let workoutID, workoutID.isEmpty || workoutID.count > 120 { return false }
        if kind == "ping" { return true }
        if kind == "command" {
            return sessionID.flatMap(UUID.init(uuidString:)) != nil && (sequence ?? 0) > 0 && workoutID != nil &&
                ["start", "pause", "resume", "finish", "discard", "associate"].contains(action ?? "")
        }
        guard let sessionID, UUID(uuidString: sessionID) != nil, let sequence, sequence > 0,
              let state, ["starting", "running", "paused", "ended", "failed"].contains(state),
              startedAt != nil, let completedSets, completedSets >= 0 else { return false }
        if let heartRate, !heartRate.isFinite || heartRate <= 0 || measuredAt == nil { return false }
        for value in [averageBpm, maxBpm] { if let value, !value.isFinite || value <= 0 || measuredAt == nil { return false } }
        for value in [activeEnergyKcal, elapsedSeconds] { if let value, !value.isFinite || value < 0 { return false } }
        if let measuredAt, !measuredAt.timeIntervalSince1970.isFinite { return false }
        return true
    }

    func supersedes(_ previous: ProbePacket?) -> Bool {
        guard isValid else { return false }
        guard let previous else { return true }
        if id == previous.id { return false }
        if kind == "workout", previous.kind == "workout" {
            if sessionID == previous.sessionID {
                if ["ended", "failed"].contains(previous.state ?? "") && !["ended", "failed"].contains(state ?? "") { return false }
                if let old = previous.workoutID, workoutID != old { return false }
                if let measuredAt, let old = previous.measuredAt, measuredAt < old { return false }
                if let elapsedSeconds, let old = previous.elapsedSeconds, elapsedSeconds < old { return false }
                return (sequence ?? 0) > (previous.sequence ?? 0)
            }
            if let date = startedAt, let oldDate = previous.startedAt { return date > oldDate }
        }
        return sentAt > previous.sentAt
    }
}

/// Persisted on the Watch: repeated WC delivery must not repeat a HealthKit action.
struct WatchCommandLedger: Codable {
    var lastSequence: Int64 = 0
    var lastSentAt = Date.distantPast
    var closedSessions: [String] = []

    static func nextSequence(after previous: Int64, now: Date = Date()) -> Int64? {
        let milliseconds = now.timeIntervalSince1970 * 1000
        guard previous >= 0, previous < Int64.max, milliseconds.isFinite,
              milliseconds >= 0, milliseconds < Double(Int64.max) else { return nil }
        return max(previous + 1, Int64(milliseconds))
    }

    mutating func accept(_ packet: ProbePacket, currentSessionID: String?, currentWorkoutID: String?, now: Date = Date()) -> Bool {
        guard packet.isValid, packet.kind == "command", let id = packet.sessionID, let sequence = packet.sequence,
              sequence > lastSequence, packet.sentAt >= lastSentAt,
              packet.sentAt.timeIntervalSince(now) <= 60,
              now.timeIntervalSince(packet.sentAt) <= (packet.action == "associate" ? 86400 : 300),
              !closedSessions.contains(id) else { return false }
        if let currentSessionID, currentSessionID != id { return false }
        if let currentWorkoutID, currentWorkoutID != packet.workoutID { return false }
        if currentSessionID == nil && !["start", "associate"].contains(packet.action ?? "") { return false }
        lastSequence = sequence
        lastSentAt = packet.sentAt
        if ["finish", "discard"].contains(packet.action ?? "") { close(id) }
        return true
    }

    mutating func close(_ sessionID: String) {
        if !closedSessions.contains(sessionID) { closedSessions.append(sessionID) }
        closedSessions = Array(closedSessions.suffix(100))
    }
}
