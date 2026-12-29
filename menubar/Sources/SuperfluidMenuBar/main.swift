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
            Image(nsImage: SuperfluidWaveLogo.menuBarTemplateImage(pointWidth: 22, pointHeight: 13.5, alpha: waveAlpha))
            if case .failed = state {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 9, weight: .bold))
            } else if case .pulling(let progress) = state, let pct = progress.percent {
                Text(String(format: "%.0f%%", pct))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
            }
        }
    }

    private var waveAlpha: CGFloat {
        switch state {
        case .running, .pulling, .starting, .draining:
            return 1.0
        case .failed:
            return 0.85
        case .stopped:
            return 0.58
        }
    }
}
