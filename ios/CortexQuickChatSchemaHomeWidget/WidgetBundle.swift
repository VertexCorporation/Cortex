// Custom bundle includes lock-screen accessories alongside the generated widget.

import WidgetKit
import SwiftUI

@main
struct CortexQuickChatSchemaHomeWidgetBundle: WidgetBundle {
  var body: some Widget {
    CortexQuickChatSchemaHomeWidget()
    if #available(iOSApplicationExtension 16.0, *) {
      CortexLockScreen()
    }
  }
}

@available(iOSApplicationExtension 16.0, *)
private struct CortexLockScreen: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CortexLockScreen", provider: Provider()) { entry in
            LockScreenView(hint: entry.data.messageHint ?? "Ask Cortex")
                .applyContainerBackground()
                .widgetURL(URL(string: "cortex://chat?homeWidget"))
        }
        .configurationDisplayName("Ask Cortex")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}

@available(iOSApplicationExtension 16.0, *)
private struct LockScreenView: View {
    @Environment(\.widgetFamily) var family
    let hint: String

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "bubble.left.fill").font(.title2)
            }.accessibilityLabel("Ask Cortex")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label("Cortex", systemImage: "bubble.left.fill").font(.headline)
                Text(hint).lineLimit(1)
            }
        default:
            Label("Cortex", systemImage: "bubble.left")
        }
    }
}
