import Foundation

/// Keeps temporary text independent of the last valid, persisted set values.
struct EditableSetInput: Equatable {
    var weightText: String
    var repsText: String

    init(weight: Double, reps: Int, locale: Locale = .current) {
        weightText = weight.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...6)))
        repsText = String(reps)
    }

    var weight: Double? {
        let text = weightText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.range(of: "^[0-9]+([.,][0-9]+)?$", options: .regularExpression) != nil,
              let value = Double(text.replacingOccurrences(of: ",", with: ".")),
              value.isFinite, (0...2000).contains(value) else { return nil }
        return value
    }

    var reps: Int? {
        let text = repsText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.range(of: "^[0-9]+$", options: .regularExpression) != nil,
              let value = Int(text), (0...1000).contains(value) else { return nil }
        return value
    }

    var canComplete: Bool { weight != nil && (reps ?? 0) > 0 }

    func applyingEdit(to original: SetEntry) -> SetEntry {
        var result = original
        result.completed = false
        if let weight { result.weight = weight }
        if let reps { result.reps = reps }
        return result
    }
}
