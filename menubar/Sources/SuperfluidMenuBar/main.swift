import AppKit
import SuperfluidMenuBarCore
import SwiftUI

@main
struct SuperfluidMenuBarApp: App {
    @StateObject private var controller = ServiceController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(controller: controller)
                .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
        } label: {
            MenuBarStatusLabel(state: controller.state)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarStatusLabel: View {
    let state: ServerLifecycleState

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbolName)
                .symbolRenderingMode(.hierarchical)
            if case .pulling(let progress) = state, let pct = progress.percent {
                Text(String(format: "%.0f%%", pct))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
            }
        }
    }

    private var symbolName: String {
        switch state {
        case .running:
            return "waveform.path.ecg"
        case .pulling:
            return "arrow.down.circle"
        case .starting, .draining:
            return "aqi.medium"
        case .failed:
            return "exclamationmark.triangle"
        case .stopped:
            return "waveform.path.ecg"
        }
    }
}
