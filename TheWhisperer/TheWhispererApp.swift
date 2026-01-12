import SwiftUI

@main
struct TheWhispererApp: App {
    @State private var appStateController = AppStateController()
    
    var body: some Scene {
        MenuBarExtra {
            RecordingPopover()
                .environment(appStateController)
        } label: {
            MenuBarIcon(state: appStateController.state)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarIcon: View {
    let state: AppState
    
    var body: some View {
        Image(systemName: iconName)
            .symbolRenderingMode(.hierarchical)
    }
    
    private var iconName: String {
        switch state {
        case .idle:
            return "waveform.circle"
        case .recording:
            return "record.circle.fill"
        case .processing:
            return "gear.circle"
        case .error:
            return "exclamationmark.circle"
        }
    }
}
