import UIKit
import background_fetch
#if canImport(ActivityKit)
import ActivityKit
#endif
import Flutter
import Security
import UserNotifications
import WebKit

func writePergamenLog(_ message: String) {
    print("[Pergamen] " + message)
    guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let logFile = dir.appendingPathComponent("pergamen_boot.log")
    let timestamp = ISO8601DateFormatter().string(from: Date())
    let line = "[\(timestamp)] \(message)\n"
    if let data = line.data(using: .utf8) {
        if let handle = try? FileHandle(forWritingTo: logFile) {
            handle.seekToEndOfFile()
            handle.write(data)
            handle.closeFile()
        } else {
            try? data.write(to: logFile, options: .atomic)
        }
    }
}

func setupCrashHandler() {
    NSSetUncaughtExceptionHandler { exception in
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let crashFile = dir.appendingPathComponent("pergamen_crash.log")
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let content = """
        === PERGAMEN CRASH REPORT ===
        Time: \(timestamp)
        Name: \(exception.name.rawValue)
        Reason: \(exception.reason ?? "Unknown reason")
        User Info: \(String(describing: exception.userInfo))
        Stack Trace:
        \(exception.callStackSymbols.joined(separator: "\n"))
        =============================
        """
        try? content.data(using: .utf8)?.write(to: crashFile, options: .atomic)
        writePergamenLog("FATAL EXCEPTION: \(exception.name.rawValue) - \(exception.reason ?? "")")
    }

    signal(SIGABRT) { sig in
        writePergamenLog("SIGNAL RECEIVED: SIGABRT (\(sig))")
    }
    signal(SIGSEGV) { sig in
        writePergamenLog("SIGNAL RECEIVED: SIGSEGV (\(sig))")
    }
    signal(SIGBUS) { sig in
        writePergamenLog("SIGNAL RECEIVED: SIGBUS (\(sig))")
    }
    signal(SIGILL) { sig in
        writePergamenLog("SIGNAL RECEIVED: SIGILL (\(sig))")
    }
}

@main
@objc class AppDelegate: FlutterAppDelegate {
    private var methodChannel: FlutterMethodChannel?
    private var tokenRotationObserver: NSObjectProtocol?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        setupCrashHandler()
        writePergamenLog("=== 1. didFinishLaunchingWithOptions entered ===")

        writePergamenLog("2. Registering GeneratedPluginRegistrant...")
        GeneratedPluginRegistrant.register(with: self)
        writePergamenLog("3. GeneratedPluginRegistrant registered successfully.")

        writePergamenLog("4. Calling super.application...")
        let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)
        writePergamenLog("5. super.application returned: \(result)")

        if let controller = window?.rootViewController as? FlutterViewController {
            writePergamenLog("6. FlutterViewController acquired, configuring method channel...")
            methodChannel = FlutterMethodChannel(
                name: "app.zan1456.folio/liveactivity",
                binaryMessenger: controller.binaryMessenger
            )
            methodChannel?.setMethodCallHandler({ [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
                guard call.method == "createLiveActivity"
                    || call.method == "endLiveActivity"
                    || call.method == "updateLiveActivity"
                    || call.method == "getCookies"
                else {
                    result(FlutterMethodNotImplemented)
                    return
                }
                self?.handleMethodCall(call, result: result)
            })

            let iconChannel = FlutterMethodChannel(
                name: "app.pergamen.students/app_icon",
                binaryMessenger: controller.binaryMessenger
            )
            iconChannel.setMethodCallHandler({ (call: FlutterMethodCall, result: @escaping FlutterResult) in
                if call.method == "setAppIcon" {
                    guard let args = call.arguments as? [String: Any],
                          let iconName = args["iconName"] as? String else {
                        result(FlutterError(code: "INVALID_ARGS", message: "iconName required", details: nil))
                        return
                    }
                    DispatchQueue.main.async {
                        guard UIApplication.shared.supportsAlternateIcons else {
                            writePergamenLog("supportsAlternateIcons returned false")
                            result(false)
                            return
                        }
                        let target = (iconName == "default" || iconName == "folio_default") ? nil : iconName
                        if UIApplication.shared.alternateIconName == target {
                            result(true)
                            return
                        }
                        UIApplication.shared.setAlternateIconName(target) { error in
                            if let error = error {
                                writePergamenLog("Error setting alternate icon to \(target ?? "default"): \(error.localizedDescription)")
                                result(FlutterError(code: "ICON_ERROR", message: error.localizedDescription, details: nil))
                            } else {
                                writePergamenLog("Alternate icon changed successfully to: \(target ?? "default")")
                                result(true)
                            }
                        }
                    }
                } else if call.method == "getCurrentIcon" {
                    DispatchQueue.main.async {
                        result(UIApplication.shared.alternateIconName ?? "default")
                    }
                } else {
                    result(FlutterMethodNotImplemented)
                }
            })

            let localNotifChannel = FlutterMethodChannel(
                name: "app.pergamen.students/local_notifications",
                binaryMessenger: controller.binaryMessenger
            )
            localNotifChannel.setMethodCallHandler({ (call: FlutterMethodCall, result: @escaping FlutterResult) in
                let center = UNUserNotificationCenter.current()
                if call.method == "requestPermission" {
                    center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                        DispatchQueue.main.async { result(granted) }
                    }
                } else if call.method == "hasPermission" {
                    center.getNotificationSettings { settings in
                        let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                        DispatchQueue.main.async { result(ok) }
                    }
                } else if call.method == "show" {
                    guard let args = call.arguments as? [String: Any] else {
                        result(false)
                        return
                    }
                    let id = String(args["id"] as? Int ?? Int.random(in: 1000...99999))
                    let title = args["title"] as? String ?? "Pergamen"
                    let body = args["body"] as? String ?? ""
                    let content = UNMutableNotificationContent()
                    content.title = title
                    content.body = body
                    content.sound = .default
                    let req = UNNotificationRequest(identifier: "pergamen_\(id)", content: content, trigger: nil)
                    center.add(req) { _ in
                        DispatchQueue.main.async { result(true) }
                    }
                } else {
                    result(FlutterMethodNotImplemented)
                }
            })

            writePergamenLog("7. Method channel configured successfully.")
        } else {
            writePergamenLog("6. Warning: rootViewController is not FlutterViewController")
        }

        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("LiveActivityDismissed"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            let deviceId = self?.getOrCreateDeviceId() ?? ""
            self?.methodChannel?.invokeMethod("liveActivityDismissed", arguments: [
                "deviceId": deviceId,
            ])
        }

        tokenRotationObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name("LiveActivityTokenUpdated"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            if let newToken = notification.object as? String {
                let deviceId = self?.getOrCreateDeviceId() ?? ""
                let bundleId = Bundle.main.bundleIdentifier ?? ""
                self?.methodChannel?.invokeMethod("liveActivityTokenUpdated", arguments: [
                    "pushToken": newToken,
                    "deviceId": deviceId,
                    "bundleId": bundleId,
                ])
            }
        }

        writePergamenLog("8. didFinishLaunchingWithOptions returning: \(result)")
        return result
    }

    override func applicationWillTerminate(_ application: UIApplication) {
        let deviceId = getOrCreateDeviceId()
        unregisterFromServer(deviceId: deviceId)
        if #available(iOS 16.2, *) {
            LiveActivityManager.stop()
        }
        if let observer = tokenRotationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func unregisterFromServer(deviceId: String) {
        guard let url = URL(string: "https://legacy-la.devbeni.lol/unregister") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["device_id": deviceId])
        let semaphore = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: request) { _, _, _ in
            semaphore.signal()
        }.resume()
        _ = semaphore.wait(timeout: .now() + 3)
    }

    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "createLiveActivity" {
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "Invalid iOS arguments received", details: nil))
                return
            }
            lessonDataDictionary = args
            globalLessonData = LessonData(from: lessonDataDictionary)
            print("swift: megkapott flutter adatok:", lessonDataDictionary)
            print("Live Activity bekapcsolva az eszközön:", checkLiveActivityFeatureAvailable())

            guard checkLiveActivityFeatureAvailable() else {
                result(nil)
                return
            }

            if #available(iOS 16.2, *) {
                LiveActivityManager.create { success in
                    let deviceId = self.getOrCreateDeviceId()
                    let bundleId = Bundle.main.bundleIdentifier ?? ""
                    result([
                        "success": success,
                        "deviceId": deviceId,
                        "bundleId": bundleId,
                    ])
                }
            } else {
                result(nil)
            }

        } else if call.method == "updateLiveActivity" {
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "Invalid iOS arguments received", details: nil))
                return
            }
            lessonDataDictionary = args
            globalLessonData = LessonData(from: lessonDataDictionary)
            if #available(iOS 16.2, *) {
                LiveActivityManager.update()
            }
            result(nil)

        } else if call.method == "endLiveActivity" {
            if #available(iOS 16.2, *) {
                LiveActivityManager.stop()
            }
            result(nil)
        } else if call.method == "getCookies" {
            guard let args = call.arguments as? [String: Any],
                  let urlString = args["url"] as? String else {
                result("")
                return
            }
            if #available(iOS 11.0, *) {
                WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
                    let host = URL(string: urlString)?.host ?? ""
                    let filtered = cookies.filter { cookie in
                        let d = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
                        return host.hasSuffix(d) || d.hasSuffix(host)
                    }
                    let cookieString = filtered.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
                    result(cookieString)
                }
            } else {
                result("")
            }
        }
    }

    private func getOrCreateDeviceId() -> String {
        let keychainKey = "refilc.live.device_id"
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: keychainKey,
            kSecReturnData as String:  true,
            kSecMatchLimit as String:  kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data,
           let existingId = String(data: data, encoding: .utf8) {
            return existingId
        }
        let newId = UUID().uuidString
        let addQuery: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: keychainKey,
            kSecValueData as String:   newId.data(using: .utf8)!,
        ]
        SecItemAdd(addQuery as CFDictionary, nil)
        return newId
    }

    private func checkLiveActivityFeatureAvailable() -> Bool {
        if #available(iOS 16.2, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
        }
        return false
    }
}
