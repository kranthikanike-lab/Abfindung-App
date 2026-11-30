import SwiftUI
import Charts

private enum ScenarioPage: Hashable { case scenarios, negotiation }

/// Sheet with two pages: saved scenarios (compare) and the negotiation helper.
struct ScenariosSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var page = ScenarioPage.scenarios

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $page) {
                    Text(tr("Szenarien")).tag(ScenarioPage.scenarios)
                    Text(tr("Verhandlung")).tag(ScenarioPage.negotiation)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Theme.pageMargin + 8).padding(.vertical, 8)

                switch page {
                case .scenarios:
                    if model.canUse(.scenarios) || Entitlements.freeScenarioLimit > 0 { ScenarioList() }
                    else { ProLockedView(feature: .scenarios) }
                case .negotiation:
                    if model.canUse(.negotiation) { NegotiationPage() }
                    else { ProLockedView(feature: .negotiation) }
                }
            }
            .background(Theme.pageBackground)
            .navigationTitle(tr("Szenarien & Verhandlung"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Fertig")) { dismiss() } } }
        }
    }
}

// MARK: Scenarios

private struct ScenarioList: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Set<UUID> = []
    @State private var askName = false
    @State private var limitReached = false
    @State private var name = ""

    private var chosen: [SavedScenario] { model.scenarios.filter { selected.contains($0.id) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Card(title: tr("Gespeicherte Szenarien"),
                     subtitle: tr("Speichern Sie die aktuellen Eingaben unter einem Namen, zum Beispiel „Angebot A“. Wählen Sie bis zu drei Szenarien aus, um sie zu vergleichen. Ein Tipp auf den Namen lädt das Szenario in die Eingaben.")) {
                    Button {
                        name = ""
                        if model.isPro || model.scenarios.count < Entitlements.freeScenarioLimit { askName = true } else { limitReached = true }
                    } label: {
                        Label(tr("Aktuelle Eingaben speichern"), systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    if model.scenarios.isEmpty {
                        Text(tr("Noch nichts gespeichert.")).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(model.scenarios) { s in
                        HStack(spacing: 10) {
                            Button { toggle(s) } label: {
                                Image(systemName: selected.contains(s.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected.contains(s.id) ? Theme.accent : .secondary)
                            }
                            .buttonStyle(.plain)
                            Button { model.loadScenario(s) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name).font(.subheadline.weight(.semibold))
                                    Text(Fmt.eur(s.inputs.bruttoAbfindung) + " · " + s.date.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Button(role: .destructive) { remove(s) } label: { Image(systemName: "trash") }
                                .buttonStyle(.plain).foregroundStyle(Theme.danger)
                        }
                    }
                }

                if chosen.count >= 2 { CompareCard(scenarios: chosen) }
            }
            .padding(.horizontal, Theme.pageMargin).padding(.bottom, 12)
        }
        .alert(tr("Name des Szenarios"), isPresented: $askName) {
            TextField(tr("z. B. Angebot A"), text: $name)
            Button(tr("Speichern")) { model.saveScenario(name: name) }
            Button(tr("Abbrechen"), role: .cancel) {}
        }
        .alert(tr("Speicherplatz belegt"), isPresented: $limitReached) {
            if Entitlements.proAvailable { Button(tr("Pro freischalten")) { AppSheets.shared.showUnlock = true } }
            Button(tr("OK"), role: .cancel) {}
        } message: {
            Text(tr("Im Basic-Umfang ist ein Szenario enthalten. Löschen Sie das gespeicherte Szenario, um ein neues zu speichern."))
        }
    }

    private func toggle(_ s: SavedScenario) {
        if selected.contains(s.id) { selected.remove(s.id) }
        else if selected.count < 3 { selected.insert(s.id) }
    }

    private func remove(_ s: SavedScenario) {
        selected.remove(s.id)
        model.scenarios.removeAll { $0.id == s.id }
    }
}

private struct CompareCard: View {
    @Environment(AppModel.self) private var model
    let scenarios: [SavedScenario]

    private struct Metric: Identifiable {
        let id = UUID()
        let title: String
        let values: [Double]
        var higherIsBetter = true
        var signed = false
    }

    var body: some View {
        let res = scenarios.map { Calculator.compute($0.inputs, pro: model.isPro) }
        let metrics: [Metric] = [
            Metric(title: tr("Brutto-Abfindung (inkl. Prämie)"), values: res.map { $0.effectiveAbfindung }),
            Metric(title: tr("Sofort-Netto (2027)"), values: res.map { $0.netVoll }),
            Metric(title: tr("Finanzamt Okt. 2028"), values: res.map { $0.erstattung }, signed: true),
            Metric(title: tr("Optimal-Netto"), values: res.map { $0.netFf }),
            Metric(title: tr("Steuersatz effektiv (%)"), values: res.map { $0.rateFinal }, higherIsBetter: false),
            Metric(title: tr("Konto-Cash Ende 2028"), values: res.map { $0.liq28 }),
        ]
        Card(title: tr("Vergleich"), subtitle: tr("Grün markiert ist der beste Wert je Zeile. Bei Szenarien ohne Pro-Funktionen zählen Steuer-Optimierung, Reichweite und Switch nicht mit.")) {
            Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    ForEach(scenarios) { s in
                        Text(s.name).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                Divider()
                ForEach(metrics) { m in
                    let best = m.higherIsBetter ? (m.values.max() ?? 0) : (m.values.min() ?? 0)
                    GridRow {
                        Text(m.title).font(.caption).foregroundStyle(.secondary).gridColumnAlignment(.leading)
                        ForEach(Array(m.values.enumerated()), id: \.offset) { _, v in
                            Text(m.title.contains("%") ? Fmt.pct(v) : (m.signed ? Fmt.signedEur(v) : Fmt.eur(v)))
                                .font(.footnote.weight(abs(v - best) < 0.5 ? .heavy : .regular))
                                .monospacedDigit()
                                .foregroundStyle(abs(v - best) < 0.5 ? Theme.success : .primary)
                                .minimumScaleFactor(0.7).lineLimit(1)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Negotiation

private struct NegotiationPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let rows = Negotiation.rows(model.inputs, pro: model.isPro)
        let month = Negotiation.extraMonth(model.inputs, pro: model.isPro)
        ScrollView {
            VStack(spacing: 10) {
                Card(title: tr("Was bringt mehr Abfindung netto?"),
                     subtitle: tr("Basis sind Ihre aktuellen Eingaben. Gezeigt wird der Zuwachs beim Optimal-Netto (nach Steuererklärung), wenn die Brutto-Abfindung um den angegebenen Betrag steigt. Wegen der Progression kommt von jedem weiteren Euro etwas weniger an.")) {
                    KPITile(label: tr("Ein zusätzliches Monatsgehalt (\(Fmt.eur(month.gross)) brutto)"),
                            value: "+ " + Fmt.eur(month.net), sub: tr("netto bei Ihnen: \(Fmt.pct(month.gross > 0 ? month.net / month.gross * 100 : 0, digits: 0))"),
                            color: Theme.success, prominent: true)

                    Chart(rows) { r in
                        BarMark(x: .value("extra", "+\(Int(r.extraGross / 1000))k"), y: .value("net", r.extraNet))
                            .foregroundStyle(Theme.accent.gradient)
                            .cornerRadius(6)
                            .annotation(position: .top) {
                                Text(Fmt.pct(r.share * 100, digits: 0)).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                            }
                    }
                    .chartYAxis { AxisMarks(position: .leading) }
                    .frame(height: 220)

                    ForEach(rows) { r in
                        HStack {
                            Text("+ " + Fmt.eur(r.extraGross)).font(.subheadline)
                            Spacer()
                            Text("+ " + Fmt.eur(r.extraNet)).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.pageMargin).padding(.bottom, 12)
        }
    }
}
