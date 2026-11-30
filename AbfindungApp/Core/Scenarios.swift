import Foundation

/// A named snapshot of all inputs (e.g. "Angebot A").
struct SavedScenario: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var date = Date()
    var inputs: Inputs
}

enum ScenarioStore {
    private static let key = "abfindungs_optimizer_scenarios_v1"

    static func load() -> [SavedScenario] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([SavedScenario].self, from: data) else { return [] }
        return list
    }

    static func save(_ list: [SavedScenario]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// One row of the negotiation table: what an extra gross amount is worth after tax.
struct NegotiationRow: Identifiable {
    var id: Double { extraGross }
    var extraGross: Double
    var net: Double
    var extraNet: Double
    /// Share of the extra gross amount that arrives as net (0...1).
    var share: Double
}

enum Negotiation {
    static let steps: [Double] = [10_000, 20_000, 30_000, 40_000, 50_000, 60_000, 80_000, 100_000]

    /// Net result of the Abfindung (after tax return) for a higher gross Abfindung. Uses the current inputs.
    static func rows(_ i: Inputs, pro: Bool) -> [NegotiationRow] {
        let base = Calculator.compute(i, pro: pro).netFf
        return steps.map { extra in
            var j = i
            j.bruttoAbfindung = i.bruttoAbfindung + extra
            let net = Calculator.compute(j, pro: pro).netFf
            return NegotiationRow(extraGross: extra, net: net, extraNet: net - base, share: extra > 0 ? (net - base) / extra : 0)
        }
    }

    /// Net value of one extra gross monthly salary on top of the Abfindung.
    static func extraMonth(_ i: Inputs, pro: Bool) -> (gross: Double, net: Double) {
        let base = Calculator.compute(i, pro: pro).netFf
        var j = i
        j.bruttoAbfindung = i.bruttoAbfindung + i.altesMonatsgehalt
        let net = Calculator.compute(j, pro: pro).netFf - base
        return (i.altesMonatsgehalt, net)
    }
}
