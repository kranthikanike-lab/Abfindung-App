import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("abfindungs_optimizer_theme_v2") private var themeRaw = ThemeChoice.system.rawValue

    var body: some View {
        @Bindable var m = model
        @Bindable var sheets = AppSheets.shared
        TabView(selection: $m.selectedTab) {
            NavigationStack { InputsView() }
                .tabItem { Label(tr("Eingaben"), systemImage: "slider.horizontal.3") }
                .tag(AppTab.inputs)
            if Entitlements.showProTabs {
                NavigationStack { OptimizationView() }
                    .tabItem { Label(tr("Steuer"), systemImage: m.isPro ? "percent" : "lock") }
                    .tag(AppTab.optimization)
            }
            NavigationStack { ResultsView() }
                .tabItem { Label(tr("Ergebnis"), systemImage: "chart.pie") }
                .tag(AppTab.results)
            if Entitlements.showProTabs {
                NavigationStack { RunwayView() }
                    .tabItem { Label(tr("Reichweite"), systemImage: m.isPro ? "hourglass" : "lock") }
                    .tag(AppTab.runway)
                NavigationStack { CrossoverView() }
                    .tabItem { Label("Switch", systemImage: m.isPro ? "arrow.left.arrow.right" : "lock") }
                    .tag(AppTab.crossover)
            }
        }
        .fontDesign(.rounded)
        .tint(Theme.accent)
        .preferredColorScheme(ThemeChoice(rawValue: themeRaw)?.scheme)
        .sheet(isPresented: $sheets.showLegal) { LegalSheet() }
        .sheet(isPresented: $sheets.showUnlock) { UnlockSheet() }
        .sheet(isPresented: $sheets.showScenarios) { ScenariosSheet() }
    }
}
