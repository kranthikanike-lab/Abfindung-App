import Foundation

/// Simulation context shared by Section C (Runway) and D (Gehalts-Switch).
struct SimCtx {
    var altesMonatsgehalt: Double
    var preMonths: Int
    var fristMonate: Int
    var abfNoTurbo: Double
    var turboFaktor: Double
    var agZveBasis: Double
    var spl: Double
    var pGehalt: Double
    var partnerZveBasis: Double
    var zb: Double
    var kinder: Double
    var kist: Double
    var ruhensAnteil: Double   // fraction (0.25 ... 0.60)
    var bav: Double
    var drvRaw: Double
    var drvTaxFree: Double
    var ruerup: Double
    var iab: Double
    var iabInvest: Double
    var gkvHoechstsatzMonat: Double
    var gkvMinMonat: Double
    var alg1Monat: Double
    var preExitGkvPflicht: Bool
    /// Health insurance contributions prepaid in 2027 (deducted as Sonderausgaben in 2027).
    var kvVor: Double = 0

    var tax: TaxCtx { TaxCtx(spl: spl, kinder: kinder, kist: kist) }
}

struct OptSaving {
    var amount = 0.0
    var savings = 0.0
    var percent: Double { amount > 0 ? savings / amount * 100 : 0 }
}

struct SplittingInfo {
    var maxPartnerGross: Double
    var advantage: Double
}

struct Results {
    // Info lines
    var jahresBrutto = 0.0
    var gkvHoechst = 0.0
    var kfb = 0.0
    var kg = 0.0
    var alg1Monat = 0.0
    var salMonthsStd = 0
    var salMonthsSpr = 0
    var sprinterBruttoPraemie = 0.0
    var ruhensMonthsSprinter = 0
    /// Share of the Abfindung counted for the Ruhenszeit (0.25 ... 0.60).
    var ruhensAnteil = 0.0
    var sperrzeitMonths = 0

    // Optimierung
    var maxRuerup = 0.0
    var ruerupSweetSpot = 0.0
    var iabSweetInvest = 0.0
    var iabSweetAbzug = 0.0
    var bav = 0.0
    var drvRaw = 0.0
    var drvTaxFree = 0.0
    var ruerup = 0.0
    var iab = 0.0
    var iabInvest = 0.0
    var totalOptVolume = 0.0
    var bavSaving = OptSaving()
    var drvSaving = OptSaving()
    var ruerupSaving = OptSaving()
    var iabSaving = OptSaving()
    var kvVor = 0.0
    var kvSaving = OptSaving()

    // Sprinter
    var isolatedNettoPraemie = 0.0
    var pureFuenftelAdvantage = 0.0
    var lostNetSalary = 0.0
    var gkvTurboSim = 0.0
    var rvSim = 0.0
    var alg1Sim = 0.0
    var sprinterGains = 0.0
    var sprinterLosses = 0.0
    var sprinterNetDiff = 0.0

    var splitting: SplittingInfo?

    // KPIs
    var netVoll = 0.0
    /// Signed: positive = Erstattung, negative = Nachzahlung (Finanzamt, Oct. 2028).
    var erstattung = 0.0
    var netFf = 0.0
    var rateUpfront = 0.0
    var rateFinal = 0.0
    var liq27 = 0.0
    var liq28 = 0.0

    // Tables
    var abfNoTurbo = 0.0
    var praemieBrutto = 0.0
    var effectiveAbfindung = 0.0
    var barBruttoTaxable = 0.0
    var barBruttoCash = 0.0
    var einbehalten = 0.0
    var kistWithheld = 0.0
    var zveAfterAll = 0.0
    var finalAbfTax = 0.0
    var kistFinal = 0.0
    var netGehaltBase = 0.0
    var gkvPenalty2027 = 0.0

    // Chart 3
    var drvFuenftelRefund2028 = 0.0
    var baseFuenftelRefund = 0.0

    var ctx: SimCtx? = nil
    var runwayStd: RunwayResult? = nil
    var runwaySpr: RunwayResult? = nil
    var crossStd: CrossoverResult? = nil
    var crossSpr: CrossoverResult? = nil
    var crossMonthlyLoss = 0.0
}

enum Calculator {
    /// Share of the Abfindung that counts for the Ruhenszeit (§ 158 SGB III):
    /// 60 %, minus 5 percentage points per 5 full years at the company and per 5 full years of age after 35, at least 25 %.
    static func ruhensAnteil(alter: Int, betriebsjahre: Int) -> Double {
        let blocks = max(0, betriebsjahre) / 5 + max(0, alter - 35) / 5
        return max(0.25, 0.60 - 0.05 * Double(blocks))
    }

    /// Number of Ruhenszeit months (§ 158 SGB III): shorter of the notice period and
    /// Abfindung × Anrechnungsanteil ÷ monthly salary, at most 12 months.
    static func ruhensMonths(abfindung: Double, monthly: Double, frist: Int, anteil: Double) -> Int {
        min(12, frist, Int((anteil * abfindung / max(1, monthly)).rounded(.up)))
    }

    /// Sperrzeit (12 weeks) cuts the ALG-1 entitlement by one quarter (rounded up).
    static func sperrzeitMonths(alg1Months: Int) -> Int {
        let total = max(0, alg1Months)
        return min(total, Int((Double(total) / 4).rounded(.up)))
    }

    /// - Parameter pro: Pro features (Steuer-Optimierung, Reichweite, Gehalts-Switch) are ignored when `false`,
    ///   so stored Pro inputs can never influence a Basic result.
    static func compute(_ i: Inputs, pro: Bool = true) -> Results {
        var r = Results()

        let alt = max(0, i.altesMonatsgehalt)
        let preMonths = max(0, i.startMonth - 1)
        let frist = max(0, i.fristMonate)
        let abfNoTurbo = max(0, i.bruttoAbfindung)
        let neues = max(0, i.neuesGehalt)
        let agFiktiv = i.agFiktivAuto ? alt * 12 : max(0, i.agFiktivGehalt)
        let zb = max(0, i.zusatzbeitrag)
        let kinder = i.kinder
        let spl = i.spl
        let pGehalt = i.splitting ? max(0, i.partnerGehalt) : 0
        let isTurbo = i.isTurbo
        let turboFaktor = max(0, i.turboFaktor)
        let fristD = Double(frist)
        let anteil = ruhensAnteil(alter: i.alter, betriebsjahre: i.betriebsjahre)
        r.ruhensAnteil = anteil
        let tc = TaxCtx(spl: spl, kinder: kinder, kist: i.kirchensteuer)
        let tcSingle = TaxCtx(spl: 1, kinder: kinder, kist: i.kirchensteuer)

        let gkvHoechst = TaxMath.gkvHoechstsatzMonat(zb, kinder: kinder)
        let gkvMin = TaxMath.gkvMindestMonat(zb, kinder: kinder)
        let alg1Monat = TaxMath.autoAlg1(monthlyGross: alt, satz: i.alg1Satz)
        let kvTyp = i.kvTyp
        let kvBeitrag = max(0, i.kvBeitragMonat)
        // Monthly cost (and deduction) in the Ruhenszeit without employer share: statutory maximum for GKV, own premium for PKV.
        let kvRuhensMonat = kvTyp == .pkv ? kvBeitrag : gkvHoechst

        r.jahresBrutto = alt * 12
        r.gkvHoechst = gkvHoechst
        r.kfb = kinder * Const.kinderFreibetrag
        r.kg = kinder * Const.kindergeld
        r.alg1Monat = alg1Monat

        // Payout is always assumed in 2027 in this version: salary months are capped at 12.
        let salMonthsStd = min(12, preMonths + frist)
        let salMonthsSpr = preMonths
        r.salMonthsStd = salMonthsStd
        r.salMonthsSpr = salMonthsSpr

        let bgNoTurbo = Double(salMonthsStd) * alt + neues
        let bgTurbo = Double(salMonthsSpr) * alt + neues
        let bg = isTurbo ? bgTurbo : bgNoTurbo

        let praemieBrutto = isTurbo ? fristD * alt * turboFaktor : 0
        r.sprinterBruttoPraemie = fristD * alt * turboFaktor
        let effAbf = abfNoTurbo + praemieBrutto
        let fullTurboAbf = abfNoTurbo + fristD * alt * turboFaktor

        let maxRuerup = max(0, Const.maxAltersvorsorge * spl
                            - min(bg, Const.bbgRV) * 0.186
                            - (i.splitting ? min(pGehalt, Const.bbgRV) * 0.186 : 0))
        r.maxRuerup = maxRuerup

        let opt = pro && i.optEnabled
        let bav = opt ? min(effAbf, i.bav) : 0
        let drvRaw = opt ? min(max(0, effAbf - bav), i.drv) : 0
        let ruerup = opt ? min(maxRuerup, i.ruerup) : 0
        let iabInvest = opt ? i.iabInvest : 0
        let iab = iabInvest * 0.5

        let drvTaxFree = drvRaw * 0.5
        let drvTaxable = drvRaw * 0.5
        let barCash = max(0, effAbf - bav - drvRaw)
        let barTaxable = max(0, effAbf - bav - drvTaxFree)

        r.bav = bav; r.drvRaw = drvRaw; r.drvTaxFree = drvTaxFree
        r.ruerup = ruerup; r.iab = iab; r.iabInvest = iabInvest
        r.totalOptVolume = bav + drvRaw + ruerup + iabInvest

        let dynRuhens = ruhensMonths(abfindung: effAbf, monthly: alt, frist: frist, anteil: anteil)
        let dynRuhensSim = ruhensMonths(abfindung: fullTurboAbf, monthly: alt, frist: frist, anteil: anteil)
        let sperrMonths = sperrzeitMonths(alg1Months: i.runwayAlg1Months)
        r.ruhensMonthsSprinter = dynRuhensSim
        r.sperrzeitMonths = sperrMonths

        let ruhensIn2027 = isTurbo ? min(dynRuhens, max(0, 12 - salMonthsSpr)) : 0
        let freeGkvGrace = (isTurbo && i.preExitGkvPflicht && ruhensIn2027 > 0) ? 1 : 0
        let payableGkv2027 = max(0, ruhensIn2027 - freeGkvGrace)
        let gkvPenalty2027 = Double(payableGkv2027) * kvRuhensMonat
        r.gkvPenalty2027 = gkvPenalty2027

        // Standard scenario (Frist absitzen)
        let sozNoTurbo = TaxMath.sozAbzug(bgNoTurbo, zb: zb, kinder: kinder)
        let barNoTurbo = max(0, abfNoTurbo - bav - drvTaxFree)
        let partnerZve = i.splitting ? TaxMath.employmentZve(pGehalt, zb: zb, kinder: kinder) : 0
        // Prepaid health insurance contributions (voluntary GKV / PKV only): deduction in 2027, available in Basic.
        let kvYears = kvTyp == .pflicht ? 0 : min(2, max(0, i.kvVorauszahlungJahre))
        let kvBase = TaxMath.employmentZve(bg, zb: zb, kinder: kinder) - gkvPenalty2027 + partnerZve
        let kvVor = min(Double(kvYears) * 12 * kvBeitrag, max(0, kvBase))
        r.kvVor = kvVor

        let zveBasisNoTurbo = TaxMath.employmentZve(bgNoTurbo, zb: zb, kinder: kinder) + partnerZve
        let taxNoTurbo = tc.annual(zveBasisNoTurbo - iab - ruerup - kvVor, fuenftel: true, abf: barNoTurbo).total
        let wealthNoTurbo = (bgNoTurbo - sozNoTurbo) + max(0, abfNoTurbo - bav - drvRaw) - taxNoTurbo

        // Active scenario
        let sozRegular = TaxMath.sozAbzug(bg, zb: zb, kinder: kinder)
        let zveBasisActive = TaxMath.employmentZve(bg, zb: zb, kinder: kinder) - gkvPenalty2027 + partnerZve
        let zveAfterAll = zveBasisActive - iab - ruerup - kvVor
        let T3res = tc.annual(zveAfterAll, fuenftel: true, abf: barTaxable)
        let T3 = T3res.total

        r.ruerupSweetSpot = jsRound(min(maxRuerup, max(0, zveBasisActive - iab - kvVor)))
        let remBeforeIab = max(0, zveBasisActive - kvVor - ruerup)
        r.iabSweetInvest = jsRound(remBeforeIab * 2)
        r.iabSweetAbzug = remBeforeIab

        // Sprinter simulation (independent of toggle)
        let ruhensSim = min(dynRuhensSim, max(0, 12 - salMonthsSpr))
        let graceSim = (i.preExitGkvPflicht && ruhensSim > 0) ? 1 : 0
        let gkvTurboSim = Double(max(0, ruhensSim - graceSim)) * kvRuhensMonat
        let zveBasisTurboSim = TaxMath.employmentZve(bgTurbo, zb: zb, kinder: kinder) - gkvTurboSim + partnerZve
        let zveAfterAllTurboSim = zveBasisTurboSim - iab - ruerup - kvVor

        let taxSalNoTurbo = tc.withholding(TaxMath.employmentZve(bgNoTurbo, zb: zb, kinder: kinder) + partnerZve).total
        let taxSalTurbo = tc.withholding(TaxMath.employmentZve(bgTurbo, zb: zb, kinder: kinder) + partnerZve).total
        let netSalNoTurbo = bgNoTurbo - sozNoTurbo - taxSalNoTurbo
        let netSalTurbo = bgTurbo - TaxMath.sozAbzug(bgTurbo, zb: zb, kinder: kinder) - taxSalTurbo
        let lostNetSalary = max(0, netSalNoTurbo - netSalTurbo)

        let taxTurboBase = tc.annual(zveAfterAllTurboSim, fuenftel: true, abf: barNoTurbo).total
        let wealthTurboBase = (bgTurbo - TaxMath.sozAbzug(bgTurbo, zb: zb, kinder: kinder))
            + max(0, abfNoTurbo - bav - drvRaw) - taxTurboBase
        let pureFuenftel = max(0, (wealthTurboBase - wealthNoTurbo) + lostNetSalary)

        let barFullTurbo = max(0, fullTurboAbf - bav - drvTaxFree)
        let taxTurboFull = tc.annual(zveAfterAllTurboSim, fuenftel: true, abf: barFullTurbo).total
        let extraTaxOnPremium = max(0, taxTurboFull - taxTurboBase)
        let isolatedNettoPraemie = max(0, (fullTurboAbf - abfNoTurbo) - extraTaxOnPremium)

        let rvSim = fristD * min(alt, Const.bbgRVMonat) * 0.186
        let alg1Sim = i.includeAlg1Loss ? Double(sperrMonths) * alg1Monat : 0
        let gains = isolatedNettoPraemie + pureFuenftel
        let losses = lostNetSalary + gkvTurboSim + rvSim + alg1Sim
        r.isolatedNettoPraemie = isolatedNettoPraemie
        r.pureFuenftelAdvantage = pureFuenftel
        r.lostNetSalary = lostNetSalary
        r.gkvTurboSim = gkvTurboSim
        r.rvSim = rvSim
        r.alg1Sim = alg1Sim
        r.sprinterGains = gains
        r.sprinterLosses = losses
        r.sprinterNetDiff = gains - losses

        // Arbeitgeber-Lohnsteuer-Einbehalt & Finanzamt
        let agZve = TaxMath.employmentZve(agFiktiv, zb: zb, kinder: kinder) + partnerZve
        let whG = tc.withholding(agZve)
        let whVoll = tc.withholding(agZve + barTaxable)
        let einbehalten = max(0, whVoll.total - whG.total)
        let kistWithheld = max(0, whVoll.kist - whG.kist)
        let netVoll = max(0, barCash - einbehalten)
        r.rateUpfront = barTaxable > 0 ? einbehalten / barTaxable * 100 : 0

        let taxNoBavDrv = tc.withholding(agZve + effAbf).total
        let upfrontSavedBavDrv = max(0, taxNoBavDrv - whVoll.total)
        let upfrontSavedBav = (bav + drvTaxFree) > 0 ? upfrontSavedBavDrv * (bav / (bav + drvTaxFree)) : 0

        let taxPaidBasePayroll = tc.withholding(TaxMath.employmentZve(bg, zb: zb, kinder: kinder) + partnerZve).total
        let netGehaltBase = bg - sozRegular - taxPaidBasePayroll

        let totalPaidYear = taxPaidBasePayroll + einbehalten
        let T0 = tc.annual(zveBasisActive, fuenftel: true, abf: effAbf).total
        let T1 = tc.annual(zveBasisActive, fuenftel: true, abf: barTaxable).total
        // Signed: negative means Nachzahlung.
        let erst = totalPaidYear - T3

        let bavAndDrvSavings = max(0, T0 - T1)
        let drvOnlyBase = max(0, effAbf - drvTaxFree)
        let tDrvOnly = tc.annual(zveBasisActive, fuenftel: true, abf: drvOnlyBase).total
        let bavOnlyBase = max(0, effAbf - bav)
        let tBavOnly = tc.annual(zveBasisActive, fuenftel: true, abf: bavOnlyBase).total
        let sBav = max(0, T0 - tBavOnly)
        let sDrv = max(0, T0 - tDrvOnly)
        let drvTotalErsparnis = (sBav + sDrv) > 0 ? bavAndDrvSavings * (sDrv / (sBav + sDrv)) : 0

        let taxWithoutDrvTaxable = tc.annual(zveAfterAll, fuenftel: true, abf: max(0, barTaxable - drvTaxable)).total
        let taxWithoutDrvTaxableNoFf = tc.annual(zveAfterAll, fuenftel: false, abf: max(0, barTaxable - drvTaxable)).total
        let taxWithDrvTaxableNoFf = tc.annual(zveAfterAll, fuenftel: false, abf: barTaxable).total
        let drvFuenftelRefund = drvTaxable > 0
            ? max(0, (taxWithDrvTaxableNoFf - taxWithoutDrvTaxableNoFf) - (T3 - taxWithoutDrvTaxable))
            : 0

        let combinedOptSavings = max(0, T1 - T3)
        let standaloneRuerup = max(0, T1 - tc.annual(zveBasisActive - ruerup, fuenftel: true, abf: barTaxable).total)
        let standaloneIab = max(0, T1 - tc.annual(zveBasisActive - iab, fuenftel: true, abf: barTaxable).total)
        let standaloneKv = max(0, T1 - tc.annual(zveBasisActive - kvVor, fuenftel: true, abf: barTaxable).total)
        let standaloneSum = standaloneRuerup + standaloneIab + standaloneKv
        let ruerupErsparnis = standaloneSum > 0 ? combinedOptSavings * (standaloneRuerup / standaloneSum) : 0
        let iabErsparnis = standaloneSum > 0 ? combinedOptSavings * (standaloneIab / standaloneSum) : 0
        let kvErsparnis = standaloneSum > 0 ? combinedOptSavings * (standaloneKv / standaloneSum) : 0

        let baseAfterAll = tc.annual(zveAfterAll, fuenftel: false, abf: 0)
        let finalAbfTax = max(0, T3 - baseAfterAll.total)
        let kistFinal = max(0, T3res.kist - baseAfterAll.kist)
        let netFf = max(0, barCash - finalAbfTax)
        r.rateFinal = barTaxable > 0 ? finalAbfTax / barTaxable * 100 : 0

        r.bavSaving = OptSaving(amount: bav, savings: upfrontSavedBav)
        r.drvSaving = OptSaving(amount: drvRaw, savings: drvTotalErsparnis)
        r.ruerupSaving = OptSaving(amount: ruerup, savings: ruerupErsparnis)
        r.iabSaving = OptSaving(amount: iabInvest, savings: iabErsparnis)
        r.kvSaving = OptSaving(amount: kvVor, savings: kvErsparnis)

        if i.splitting {
            let userZve = TaxMath.employmentZve(bg, zb: zb, kinder: kinder) - gkvPenalty2027 - iab - ruerup - kvVor
            let maxPartner = TaxMath.maxPartnerGrossForSplitting(userZve: userZve, taxableAbf: barTaxable,
                                                                 kinder: kinder, zb: zb, kist: i.kirchensteuer)
            // Single assessment comparison: Rürup is split half/half between the partners.
            let userZveHalf = TaxMath.employmentZve(bg, zb: zb, kinder: kinder) - gkvPenalty2027 - iab - ruerup / 2 - kvVor
            let vSingle = tcSingle.annual(userZveHalf, fuenftel: true, abf: barTaxable).total
                + tcSingle.annual(TaxMath.employmentZve(pGehalt, zb: zb, kinder: kinder) - ruerup / 2,
                                  fuenftel: false, abf: 0).total
            r.splitting = SplittingInfo(maxPartnerGross: maxPartner, advantage: vSingle - T3)
        }

        let liq27 = netVoll + netGehaltBase - ruerup - iabInvest - gkvPenalty2027 - kvVor
        let liq28 = liq27 + erst

        r.netVoll = netVoll
        r.erstattung = erst
        r.netFf = netFf
        r.liq27 = liq27
        r.liq28 = liq28
        r.abfNoTurbo = abfNoTurbo
        r.praemieBrutto = praemieBrutto
        r.effectiveAbfindung = effAbf
        r.barBruttoTaxable = barTaxable
        r.barBruttoCash = barCash
        r.einbehalten = einbehalten
        r.kistWithheld = kistWithheld
        r.zveAfterAll = zveAfterAll
        r.finalAbfTax = finalAbfTax
        r.kistFinal = kistFinal
        r.netGehaltBase = netGehaltBase
        r.drvFuenftelRefund2028 = drvFuenftelRefund
        r.baseFuenftelRefund = erst - drvFuenftelRefund - ruerupErsparnis - iabErsparnis - kvErsparnis

        var ctx = SimCtx(altesMonatsgehalt: alt, preMonths: preMonths, fristMonate: frist, abfNoTurbo: abfNoTurbo,
                         turboFaktor: turboFaktor, agZveBasis: agZve, spl: spl, pGehalt: pGehalt,
                         partnerZveBasis: partnerZve, zb: zb, kinder: kinder, kist: i.kirchensteuer,
                         ruhensAnteil: anteil, bav: bav, drvRaw: drvRaw,
                         drvTaxFree: drvTaxFree, ruerup: ruerup, iab: iab, iabInvest: iabInvest,
                         gkvHoechstsatzMonat: kvRuhensMonat, gkvMinMonat: gkvMin, alg1Monat: alg1Monat,
                         preExitGkvPflicht: i.preExitGkvPflicht)
        ctx.kvVor = kvVor
        r.ctx = ctx

        if pro && i.runwayEnabled {
            r.runwayStd = Runway.simulate(ctx, i, sprinter: false)
            r.runwaySpr = Runway.simulate(ctx, i, sprinter: true)
        }

        if pro && i.crossoverEnabled {
            let newMonthly = i.crossoverPerYear ? max(0, i.crossoverNewGross) / 12 : max(0, i.crossoverNewGross)
            let delay = max(0, i.crossoverDelayMonths)
            let growth = i.crossoverGrowth / 100
            let cStd = Crossover.simulate(ctx, i, sprinter: false, newMonthlyGross: newMonthly, delay: delay, growth: growth)
            let cSpr = Crossover.simulate(ctx, i, sprinter: true, newMonthlyGross: newMonthly, delay: delay, growth: growth)
            r.crossStd = cStd
            r.crossSpr = cSpr
            r.crossMonthlyLoss = max(0, cStd.baseOldNet - cStd.baseNewNet)
        }
        return r
    }
}
