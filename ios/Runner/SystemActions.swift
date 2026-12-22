import AppIntents
import Flutter
import ImageIO
import UIKit
import UniformTypeIdentifiers

enum SystemActions {
    static var channel: FlutterMethodChannel?
    private static var pending: [[String: String]] = []
    private static let reader = DispatchQueue(label: "com.vertex.cortex.import")

    static func bind(_ messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "com.vertex.cortex/actions", binaryMessenger: messenger)
        channel?.setMethodCallHandler { call, result in
            guard call.method == "take" else { return result(FlutterMethodNotImplemented) }
            if !pending.isEmpty { return result(pending.removeFirst()) }
            reader.async {
                let draft = try? SharedDraft.take()
                DispatchQueue.main.async { result(draft) }
            }
        }
    }

    static func compose(_ text: String = "") {
        pending.append(["text": String(text.prefix(32000))])
        channel?.invokeMethod("available", arguments: nil)
    }

}

@available(iOS 16.0, *)
struct OpenCortexChat: AppIntent {
    static var title: LocalizedStringResource = "Open Cortex Chat"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        SystemActions.compose()
        return .result()
    }
}

@available(iOS 16.0, *)
struct AskCortex: AppIntent {
    static var title: LocalizedStringResource = "Ask Cortex"
    static var openAppWhenRun = true
    @Parameter(title: "Question", requestValueDialog: "What would you like to ask?") var question: String

    @MainActor func perform() async throws -> some IntentResult {
        SystemActions.compose(question)
        return .result()
    }
}

@available(iOS 16.0, *)
struct AskAboutScreenshot: AppIntent {
    static var title: LocalizedStringResource = "Ask Cortex About an Image"
    static var openAppWhenRun = true
    @Parameter(title: "Screenshot", supportedTypeIdentifiers: ["public.image"]) var screenshot: IntentFile

    func perform() async throws -> some IntentResult {
        let image = try SharedDraft.jpeg(CGImageSourceCreateWithData(screenshot.data as CFData, nil))
        try SharedDraft(text: "", image: image).save()
        await MainActor.run { SystemActions.channel?.invokeMethod("available", arguments: nil) }
        return .result()
    }
}

@available(iOS 16.0, *)
struct CortexShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskCortex(), phrases: ["Ask \(.applicationName)"],
                    shortTitle: "Ask Cortex", systemImageName: "bubble.left")
        AppShortcut(intent: OpenCortexChat(), phrases: ["Start a chat in \(.applicationName)"],
                    shortTitle: "Open Cortex Chat", systemImageName: "square.and.pencil")
    }
}
