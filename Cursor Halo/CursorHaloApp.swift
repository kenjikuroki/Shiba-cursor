import SwiftUI

@main
struct CursorHaloApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings = HaloSettings.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(settings)
        } label: {
            Image(systemName: menuBarSymbol)
                .accessibilityLabel(Text("app.name", comment: "App name"))
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarSymbol: String {
        settings.isEnabled ? "circle.dashed.inset.filled" : "circle.dashed"
    }
}
