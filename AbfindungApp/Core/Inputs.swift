import Foundation

enum GkvMode: String, Codable, CaseIterable, Identifiable {
    case min, fam, custom
    var id: String { rawValue }
    var label: String {
        switch self {
        case .min: return tr("Freiwillig GKV Mindestbeitrag (~280 €/Mo)")
        case .fam: return tr("Familienversicherung Partner/in (0 €/Mo)")
        case .custom: return tr("Individuell (€/Mo)")
        }
    }

    /// Short label for the segmented control.
    var shortLabel: String {
        switch self {
        case .min: return tr("Mindestbeitrag")
        case .fam: return tr("Familie")
        case .custom: return tr("Eigener Betrag")
        }
    }
}

/// Health insurance before the exit.
enum KvTyp: String, Codable, CaseIterable, Identifiable {
    case pflicht, freiwillig, pkv
    var id: String { rawValue }
    var label: String {
        switch self {
        case .pflicht: return tr("Pflicht")
        case .freiwillig: return tr("Freiwillig")
        case .pkv: return tr("PKV")
        }
    }
}

/// All user inputs (mirrors the form fields of the HTML calculator, incl. its defaults).
struct Inputs: Codable, Equatable {
    // A. Basis
    var altesMonatsgehalt = 7000.0
    var startMonth = 4
    var fristMonate = 5
    var bruttoAbfindung = 150_000.0
    var neuesGehalt = 0.0
    /// true: notional employer salary = 12 × monthly salary (default); false: use `agFiktivGehalt`.
    var agFiktivAuto = true
    var agFiktivGehalt = 84_000.0
    var zusatzbeitrag = 2.9
    /// Health insurance type before the exit: compulsory GKV, voluntary GKV or private (PKV).
    var kvTyp = KvTyp.pflicht
    /// Monthly contribution for the basic health and care cover (voluntary GKV incl. Pflege, or PKV basic share).
    var kvBeitragMonat = 300.0
    /// Years of health insurance contributions paid in advance in 2027 (0 ... 2), only voluntary GKV and PKV.
    var kvVorauszahlungJahre = 0
    var kinder = 0.5
    /// Kirchensteuersatz as fraction: 0 (keine), 0.08 (BY, BW), 0.09 (übrige Länder).
    var kirchensteuer = 0.0
    var splitting = false
    var partnerGehalt = 45_000.0

    // Sprinter
    var isTurbo = false
    var turboFaktor = 1.5
    var alg1Satz = 0.67
    var includeAlg1Loss = false
    /// Age and years at the company determine which share of the Abfindung counts for the Ruhenszeit (§ 158 SGB III).
    var alter = 45
    var betriebsjahre = 10

    // B. Steuer-Optimierung
    var optEnabled = false
    var bav = 0.0
    var drv = 0.0
    var drvMax = 60_000.0
    var ruerup = 0.0
    var iabInvest = 0.0

    // C. Runway (Pro)
    var runwayEnabled = false
    var runwayExpenses = 3500.0
    var runwayAlg1Months = 12
    var runwayUpfrontSpend = 0.0
    var runwayGkvMode = GkvMode.min
    var runwayCustomGkv = 650.0
    var runwayRealReturn = 0.0
    var runwayMinijob = 0.0
    var runwayIncludeSalarySavings = true
    var runwayCapRuerupSweetSpot = true

    // D. Crossover (Pro)
    var crossoverEnabled = false
    var crossoverNewGross = 5500.0
    var crossoverPerYear = false
    var crossoverDelayMonths = 0
    var crossoverGrowth = 2.0

    enum CodingKeys: String, CodingKey {
        case altesMonatsgehalt, startMonth, fristMonate, bruttoAbfindung, neuesGehalt, agFiktivAuto, agFiktivGehalt, zusatzbeitrag, kvTyp, kvBeitragMonat, kvVorauszahlungJahre, kinder, kirchensteuer, splitting, partnerGehalt, isTurbo, turboFaktor, alg1Satz, includeAlg1Loss, alter, betriebsjahre, optEnabled, bav, drv, drvMax, ruerup, iabInvest, runwayEnabled, runwayExpenses, runwayAlg1Months, runwayUpfrontSpend, runwayGkvMode, runwayCustomGkv, runwayRealReturn, runwayMinijob, runwayIncludeSalarySavings, runwayCapRuerupSweetSpot, crossoverEnabled, crossoverNewGross, crossoverPerYear, crossoverDelayMonths, crossoverGrowth
    }

    var spl: Double { splitting ? 2 : 1 }

    /// Compulsorily insured members get one free month of cover during the Ruhenszeit (§ 19 Abs. 2 SGB V).
    var preExitGkvPflicht: Bool {
        get { kvTyp == .pflicht }
        set { kvTyp = newValue ? .pflicht : (kvTyp == .pkv ? .pkv : .freiwillig) }
    }
}

enum Preset { case sprinterSweet, runwayCheck, gehaltsSwitch, reset }

/// Tolerant decoding: fields added in later versions fall back to their defaults, so saved inputs and scenarios survive updates.
extension Inputs {
    private enum LegacyKeys: String, CodingKey { case preExitGkvPflicht }

    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let v = try c.decodeIfPresent(Double.self, forKey: .altesMonatsgehalt) { altesMonatsgehalt = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .startMonth) { startMonth = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .fristMonate) { fristMonate = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .bruttoAbfindung) { bruttoAbfindung = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .neuesGehalt) { neuesGehalt = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .agFiktivAuto) { agFiktivAuto = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .agFiktivGehalt) { agFiktivGehalt = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .zusatzbeitrag) { zusatzbeitrag = v }
        if let v = try c.decodeIfPresent(KvTyp.self, forKey: .kvTyp) { kvTyp = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .kvBeitragMonat) { kvBeitragMonat = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .kvVorauszahlungJahre) { kvVorauszahlungJahre = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .kinder) { kinder = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .kirchensteuer) { kirchensteuer = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .splitting) { splitting = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .partnerGehalt) { partnerGehalt = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .isTurbo) { isTurbo = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .turboFaktor) { turboFaktor = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .alg1Satz) { alg1Satz = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .includeAlg1Loss) { includeAlg1Loss = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .alter) { alter = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .betriebsjahre) { betriebsjahre = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .optEnabled) { optEnabled = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .bav) { bav = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .drv) { drv = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .drvMax) { drvMax = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .ruerup) { ruerup = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .iabInvest) { iabInvest = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .runwayEnabled) { runwayEnabled = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .runwayExpenses) { runwayExpenses = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .runwayAlg1Months) { runwayAlg1Months = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .runwayUpfrontSpend) { runwayUpfrontSpend = v }
        if let v = try c.decodeIfPresent(GkvMode.self, forKey: .runwayGkvMode) { runwayGkvMode = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .runwayCustomGkv) { runwayCustomGkv = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .runwayRealReturn) { runwayRealReturn = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .runwayMinijob) { runwayMinijob = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .runwayIncludeSalarySavings) { runwayIncludeSalarySavings = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .runwayCapRuerupSweetSpot) { runwayCapRuerupSweetSpot = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .crossoverEnabled) { crossoverEnabled = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .crossoverNewGross) { crossoverNewGross = v }
        if let v = try c.decodeIfPresent(Bool.self, forKey: .crossoverPerYear) { crossoverPerYear = v }
        if let v = try c.decodeIfPresent(Int.self, forKey: .crossoverDelayMonths) { crossoverDelayMonths = v }
        if let v = try c.decodeIfPresent(Double.self, forKey: .crossoverGrowth) { crossoverGrowth = v }
        // Older versions stored the insurance status as a Bool.
        if !c.contains(.kvTyp) {
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            if let pflicht = try legacy.decodeIfPresent(Bool.self, forKey: .preExitGkvPflicht) {
                kvTyp = pflicht ? .pflicht : .freiwillig
            }
        }
    }
}
