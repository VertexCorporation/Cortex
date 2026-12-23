import Network
import UserNotifications
import AVFoundation
import UIKit
import Flutter
import flutter_downloader

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    private var maskPreview = false
    private let networkMonitor = NWPathMonitor()
    private var covers: [UIView] = []

    @objc private func hidePreview() {
        guard maskPreview, covers.isEmpty else { return }
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
        for window in windows where !window.isHidden && window.windowLevel == .normal {
            let cover = UIView(frame: window.bounds)
            cover.backgroundColor = .black
            cover.alpha = UIAccessibility.isReduceMotionEnabled ? 1 : 0
            cover.autoresizingMask = [.flexibleHeight, .flexibleWidth]
            window.addSubview(cover)
            covers.append(cover)
            UIView.animate(withDuration: 0.165) { cover.alpha = 1 }

        }
    }

    @objc private func sealPreview() {
        hidePreview()
        for cover in covers {
            cover.layer.removeAllAnimations()
            cover.alpha = 1
        }
    }

    @objc private func restorePreview() {
        let outgoing = covers
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.165,
                       delay: 0, options: [.beginFromCurrentState], animations: {
            outgoing.forEach { $0.alpha = 0 }
        }, completion: { _ in outgoing.forEach { $0.removeFromSuperview() } })
        covers.removeAll()
    }

    private var previousVoiceAudioConfiguration: (
        category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    )?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        networkMonitor.start(queue: DispatchQueue(label: "cortex.wifi"))
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(hidePreview),
            name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(sealPreview),
            name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(restorePreview),
            name: UIApplication.didBecomeActiveNotification, object: nil)
        FlutterDownloaderPlugin.setPluginRegistrantCallback(registerPlugins)
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        let registry = engineBridge.pluginRegistry
        GeneratedPluginRegistrant.register(with: registry)
        LlamaService.register(with: registry.registrar(forPlugin: "LlamaService")!)
        let messenger = engineBridge.applicationRegistrar.messenger()

        SystemActions.bind(messenger)
        let preferences = FlutterMethodChannel(name: "com.vertex.cortex/preferences", binaryMessenger: messenger)
        preferences.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(FlutterMethodNotImplemented); return }
            switch call.method {
            case "wifi":
                let path = self.networkMonitor.currentPath
                result(path.status == .satisfied && path.usesInterfaceType(.wifi))
            case "maskPreview":
                self.maskPreview = call.arguments as? Bool ?? false
                if !self.maskPreview { self.restorePreview() }
                result(nil)
            default: result(FlutterMethodNotImplemented)
            }
        }

        // MEMORY CHANNEL
        let memoryChannel = FlutterMethodChannel(name: "com.vertex.cortex/memory",
            binaryMessenger: messenger)
        memoryChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "getDeviceMemory" {
                result(self.getTotalRAMInMB())
            } else if call.method == "getUsedMemory" {
                result(self.getUsedRAMInMB())
            } else {
                result(FlutterMethodNotImplemented)
            }
        }

        // STORAGE CHANNEL
        let storageChannel = FlutterMethodChannel(name: "com.vertex.cortex/storage",
            binaryMessenger: messenger)
        storageChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "getFreeStorage" {
                result(self.getFreeDiskSpaceInMB())
            } else if call.method == "getTotalStorage" {
                result(self.getTotalDiskSpaceInMB())
            } else {
                result(FlutterMethodNotImplemented)
            }
        }

        let voiceAudioChannel = FlutterMethodChannel(name: "com.vertex.cortex/voice_audio",
            binaryMessenger: messenger)
        voiceAudioChannel.setMethodCallHandler { [weak self] call, result in
            self?.handleVoiceAudio(call, result: result)
        }

    }

    private func handleVoiceAudio(_ call: FlutterMethodCall, result: FlutterResult) {
        let session = AVAudioSession.sharedInstance()
        do {
            switch call.method {
            case "activate":
                if previousVoiceAudioConfiguration == nil {
                    previousVoiceAudioConfiguration = (session.category, session.mode, session.categoryOptions)
                }
                let options: AVAudioSession.CategoryOptions = [
                    .mixWithOthers, .defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP
                ]
                if session.category != .playAndRecord || session.mode != .voiceChat
                    || session.categoryOptions != options {
                    try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
                }
                try session.setActive(true)
            case "deactivate":
                if let previous = previousVoiceAudioConfiguration {
                    var releaseError: Error?
                    do {
                        try session.setActive(false, options: .notifyOthersOnDeactivation)
                    } catch {
                        releaseError = error
                    }
                    do {
                        try session.setCategory(previous.category, mode: previous.mode, options: previous.options)
                    } catch {
                        if releaseError == nil {
                            releaseError = error
                        }
                    }
                    if let releaseError = releaseError {
                        throw releaseError
                    }
                    previousVoiceAudioConfiguration = nil
                }
            default:
                result(FlutterMethodNotImplemented)
                return
            }
            result(nil)
        } catch {
            result(FlutterError(code: "voice_audio_session", message: error.localizedDescription, details: nil))
        }
    }

    private func getTotalRAMInMB() -> Int {
        return Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024))
    }

    private func getUsedRAMInMB() -> Int {
        var taskInfo = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &taskInfo) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }

        if kerr == KERN_SUCCESS {
            return Int(taskInfo.resident_size / (1024 * 1024))
        } else {
            return 0
        }
    }

    private func getTotalDiskSpaceInMB() -> Int {
        do {
            let systemAttributes = try FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory() as String)
            if let space = systemAttributes[FileAttributeKey.systemSize] as? NSNumber {
                return Int(space.int64Value / (1024 * 1024))
            }
        } catch {
            return 0
        }
        return 0
    }

    private func getFreeDiskSpaceInMB() -> Int {
        do {
            let systemAttributes = try FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory() as String)
            if let space = systemAttributes[FileAttributeKey.systemFreeSize] as? NSNumber {
                return Int(space.int64Value / (1024 * 1024))
            }
        } catch {
            return 0
        }
        return 0
    }
}

private func registerPlugins(registry: FlutterPluginRegistry) {
    if (!registry.hasPlugin("vn.hunghd.flutterdownloader.FlutterDownloaderPlugin")) {
        FlutterDownloaderPlugin.register(with: registry.registrar(forPlugin: "vn.hunghd.flutterdownloader.FlutterDownloaderPlugin")!)
    }
}
