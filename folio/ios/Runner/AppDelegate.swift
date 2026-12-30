import UIKit
import SwiftUI
import Combine
import CoreMotion
import WidgetKit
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
    private var accelerometerHandler: PergamenAccelerometerStreamHandler?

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

            let homeWidgetChannel = FlutterMethodChannel(
                name: "app.pergamen.students/home_widget",
                binaryMessenger: controller.binaryMessenger
            )
            homeWidgetChannel.setMethodCallHandler({ (call: FlutterMethodCall, result: @escaping FlutterResult) in
                if call.method == "updateWidgetData" {
                    guard let args = call.arguments as? [String: Any],
                          let json = args["json"] as? String else {
                        result(false)
                        return
                    }
                    let groupIds = Self.discoverPergamenAppGroups()
                    var wroteContainerCount = 0
                    for gid in groupIds {
                        if let sharedDefaults = UserDefaults(suiteName: gid) {
                            sharedDefaults.set(json, forKey: "pergamen_widget_payload")
                            sharedDefaults.synchronize()
                        }
                        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gid) {
                            let fileURL = containerURL.appendingPathComponent("pergamen_widget_payload.json")
                            if let data = json.data(using: .utf8) {
                                do {
                                    try data.write(to: fileURL, options: .atomic)
                                    wroteContainerCount += 1
                                } catch {
                                    writePergamenLog("Widget write failed for \(gid): \(error.localizedDescription)")
                                }
                            }
                        }
                    }
                    UserDefaults.standard.set(json, forKey: "pergamen_widget_payload")
                    let wroteKeychainCount = Self.writeWidgetKeychain(json: json)
                    writePergamenLog("Widget data synced across \(groupIds.count) group(s); containers=\(wroteContainerCount), keychain=\(wroteKeychainCount)")
                    if #available(iOS 14.0, *) {
                        WidgetCenter.shared.reloadTimelines(ofKind: "PergamenHomeScreenWidget")
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                    result(true)
                } else {
                    result(FlutterMethodNotImplemented)
                }
            })

            let liquidGlassChannel = FlutterMethodChannel(
                name: "app.pergamen.students/liquid_glass",
                binaryMessenger: controller.binaryMessenger
            )
            liquidGlassChannel.setMethodCallHandler({ (call: FlutterMethodCall, result: @escaping FlutterResult) in
                if call.method == "isSupported" {
                    if #available(iOS 26.0, *) {
                        result(true)
                    } else {
                        result(false)
                    }
                } else {
                    result(FlutterMethodNotImplemented)
                }
            })

            let accelHandler = PergamenAccelerometerStreamHandler()
            self.accelerometerHandler = accelHandler
            let accelChannel = FlutterEventChannel(
                name: "app.pergamen.students/accelerometer",
                binaryMessenger: controller.binaryMessenger
            )
            accelChannel.setStreamHandler(accelHandler)

            if let registrar = self.registrar(forPlugin: "PergamenLiquidGlassNavbarPlugin") {
                registrar.register(
                    PergamenLiquidGlassNavbarFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_navbar"
                )
                registrar.register(
                    PergamenLiquidGlassButtonFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_button"
                )
                registrar.register(
                    PergamenLiquidGlassMenuFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_menu"
                )
                registrar.register(
                    PergamenLiquidGlassSegmentedFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_segmented"
                )
                registrar.register(
                    PergamenLiquidGlassSwitchFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_switch"
                )
                registrar.register(
                    PergamenLiquidGlassSliderFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_slider"
                )
                registrar.register(
                    PergamenLiquidGlassWeekStepperFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_week_stepper"
                )
                registrar.register(
                    PergamenLiquidGlassSurfaceFactory(messenger: controller.binaryMessenger),
                    withId: "app.pergamen.students/liquid_glass_surface"
                )
                writePergamenLog("LiquidGlass PlatformView factories registered successfully.")
            }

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

    static func discoverPergamenAppGroups() -> [String] {
        var result: [String] = []
        func add(_ gid: String) {
            let trimmed = gid.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !result.contains(trimmed) {
                result.append(trimmed)
            }
        }

        let bURL = Bundle.main.bundleURL
        let provURL = bURL.appendingPathComponent("embedded.mobileprovision")
        if let rawData = try? Data(contentsOf: provURL),
           let latin = String(data: rawData, encoding: .isoLatin1),
           let startRange = latin.range(of: "<plist"),
           let endRange = latin.range(of: "</plist>"),
           startRange.lowerBound < endRange.upperBound {
            let xmlSlice = String(latin[startRange.lowerBound..<endRange.upperBound])
            if let plistData = xmlSlice.data(using: .utf8),
               let plist = (try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil)) as? [String: Any],
               let ent = plist["Entitlements"] as? [String: Any],
               let groups = ent["com.apple.security.application-groups"] as? [String] {
                for g in groups { add(g) }
            }
        }

        if let altGroups = Bundle.main.object(forInfoDictionaryKey: "ALTApplicationGroups") as? [String] {
            for g in altGroups { add(g) }
        }

        if let bid = Bundle.main.bundleIdentifier, !bid.isEmpty {
            add("group.\(bid)")
        }
        add("group.app.pergamen.students")
        return result
    }

    static func discoverSharedKeychainGroups() -> [String] {
        var result: [String] = []
        func add(_ g: String) {
            let trimmed = g.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !trimmed.contains("*") && !result.contains(trimmed) {
                result.append(trimmed)
            }
        }

        let baseBid = Bundle.main.bundleIdentifier ?? "app.pergamen.students"
        let provURL = Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision")
        if let rawData = try? Data(contentsOf: provURL),
           let latin = String(data: rawData, encoding: .isoLatin1),
           let startRange = latin.range(of: "<plist"),
           let endRange = latin.range(of: "</plist>"),
           startRange.lowerBound < endRange.upperBound {
            let xmlSlice = String(latin[startRange.lowerBound..<endRange.upperBound])
            if let plistData = xmlSlice.data(using: .utf8),
               let plist = (try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil)) as? [String: Any],
               let ent = plist["Entitlements"] as? [String: Any] {
                var teamPrefix = ""
                if let teams = ent["com.apple.developer.team-identifier"] as? String, !teams.isEmpty {
                    teamPrefix = teams
                } else if let teamsArr = plist["TeamIdentifier"] as? [String], let first = teamsArr.first {
                    teamPrefix = first
                }
                if let appId = ent["application-identifier"] as? String, !appId.isEmpty {
                    if teamPrefix.isEmpty, let dot = appId.firstIndex(of: ".") {
                        teamPrefix = String(appId[..<dot])
                    }
                    add(appId)
                }
                if !teamPrefix.isEmpty {
                    add("\(teamPrefix).app.pergamen.widget.shared")
                    add("\(teamPrefix).\(baseBid)")
                }
                if let kcGroups = ent["keychain-access-groups"] as? [String] {
                    for g in kcGroups {
                        if g.hasSuffix(".*") {
                            let prefix = String(g.dropLast(2))
                            add("\(prefix).app.pergamen.widget.shared")
                            add("\(prefix).\(baseBid)")
                        } else {
                            add(g)
                        }
                    }
                }
            }
        }
        return result
    }

    static func writeWidgetKeychain(json: String) -> Int {
        guard let data = json.data(using: .utf8) else { return 0 }
        let groups = discoverSharedKeychainGroups()
        var targets: [String?] = groups.map { Optional($0) }
        targets.append(nil)
        var wrote = 0
        for group in targets {
            var query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "app.pergamen.widget.shared",
                kSecAttrAccount as String: "payload_json",
            ]
            if let g = group {
                query[kSecAttrAccessGroup as String] = g
            }
            SecItemDelete(query as CFDictionary)
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            if SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess {
                wrote += 1
            }
        }
        return wrote
    }
}

final class PergamenAccelerometerStreamHandler: NSObject, FlutterStreamHandler {
    private let motionManager = CMMotionManager()

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        guard motionManager.isAccelerometerAvailable else { return nil }
        motionManager.accelerometerUpdateInterval = 1.0 / 60.0
        motionManager.startAccelerometerUpdates(to: .main) { data, _ in
            guard let a = data?.acceleration else { return }
            events([-a.x * 9.81, -a.y * 9.81, -a.z * 9.81])
        }
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        if motionManager.isAccelerometerActive {
            motionManager.stopAccelerometerUpdates()
        }
        return nil
    }
}

// MARK: - iOS 26+ Native Liquid Glass Navbar & Menu PlatformView

final class PergamenLiquidGlassNavbarFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassNavbarView(
                frame: frame,
                viewId: viewId,
                args: args,
                messenger: messenger
            )
        } else {
            return PergamenFallbackEmptyPlatformView(
                frame: frame,
                viewId: viewId,
                messenger: messenger
            )
        }
    }
}

final class PergamenFallbackEmptyPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel

    init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.container.backgroundColor = .clear
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_navbar_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()
        self.channel.setMethodCallHandler { _, result in result(nil) }
    }

    func view() -> UIView {
        return container
    }
}

@available(iOS 26.0, *)
struct PergamenMorePageItem: Identifiable, Equatable {
    let id: String
    let title: String
    let sfSymbol: String
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassMoreStore: ObservableObject {
    @Published var isDark: Bool = false
    @Published var tintColor: Color = .accentColor
    @Published var userName: String = ""
    @Published var profileTitle: String = "Profil"
    @Published var settingsTitle: String = "Beállítások"
    @Published var updateTitle: String = "Frissítés elérhető"
    @Published var moreLabel: String = "Több"
    @Published var hasUpdate: Bool = false
    @Published var avatarImage: UIImage? = nil
    @Published var morePages: [PergamenMorePageItem] = []
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassMoreMenuView: View {
    @ObservedObject var store: PergamenLiquidGlassMoreStore
    let onAction: (String) -> Void

    var body: some View {
        GlassEffectContainer {
            Menu {
                Section {
                    Button {
                        onAction("profile")
                    } label: {
                        Label(
                            store.userName.isEmpty
                                ? store.profileTitle
                                : store.userName,
                            systemImage: "person.crop.circle.fill"
                        )
                    }
                }

                if !store.morePages.isEmpty {
                    Section {
                        ForEach(store.morePages) { item in
                            Button {
                                onAction("page:\(item.id)")
                            } label: {
                                Label(item.title, systemImage: item.sfSymbol)
                            }
                        }
                    }
                }

                Section {
                    if store.hasUpdate {
                        Button {
                            onAction("update")
                        } label: {
                            Label(store.updateTitle, systemImage: "arrow.down.circle.fill")
                        }
                    }
                    Button {
                        onAction("settings")
                    } label: {
                        Label(store.settingsTitle, systemImage: "gearshape.fill")
                    }
                }
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(store.isDark ? Color.white : Color.black)
                        .frame(width: 52, height: 52)

                    if store.hasUpdate {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 10, height: 10)
                            .offset(x: -4, y: 4)
                    }
                }
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: Circle())
            }
            .menuOrder(.fixed)
            .accessibilityLabel(Text(store.moreLabel))
        }
        .tint(store.tintColor)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassPassthroughContainer: UIView {
    weak var tabBar: UITabBar?
    weak var moreHostView: UIView?
    var moreCenterYConstraint: NSLayoutConstraint?

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let bar = tabBar, let constraint = moreCenterYConstraint else { return }
        bar.layoutIfNeeded()
        let barSafeMidY = bar.safeAreaLayoutGuide.layoutFrame.midY
        if let platter = bar.subviews.first(where: { !$0.isHidden && $0.frame.height >= 40 && $0.frame.height <= 72 }) {
            let offset = platter.frame.midY - barSafeMidY
            if abs(constraint.constant - offset) > 0.5 {
                constraint.constant = offset
            }
        } else if abs(constraint.constant) > 0.5 {
            constraint.constant = 0
        }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if let more = moreHostView, !more.isHidden {
            let ptInMore = convert(point, to: more)
            if more.bounds.insetBy(dx: -4, dy: -4).contains(ptInMore) {
                return more.hitTest(ptInMore, with: event) ?? more
            }
        }
        let hit = super.hitTest(point, with: event)
        if hit === self {
            if let bar = tabBar, point.y >= 0 && point.y < bar.frame.minY {
                let ptInBar = CGPoint(x: point.x - bar.frame.minX, y: 8)
                if let forwarded = bar.hitTest(ptInBar, with: event), forwarded !== bar {
                    return forwarded
                }
            }
            return nil
        }
        return hit
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassNavbarView: NSObject, FlutterPlatformView, UITabBarDelegate {
    private let channel: FlutterMethodChannel
    private let container: PergamenLiquidGlassPassthroughContainer
    private let tabBar: UITabBar
    private let moreStore: PergamenLiquidGlassMoreStore
    private var hostingController: UIHostingController<PergamenLiquidGlassMoreMenuView>?

    private var currentTabs: [String] = []
    private var currentLabels: [String] = []
    private var currentIndex: Int = 0
    private var lastAvatarBase64: String = ""

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_navbar_\(viewId)",
            binaryMessenger: messenger
        )
        self.container = PergamenLiquidGlassPassthroughContainer(frame: frame)
        self.tabBar = UITabBar(frame: .zero)
        self.moreStore = PergamenLiquidGlassMoreStore()

        super.init()

        container.backgroundColor = .clear
        // Clip drop shadow overflow while 14pt top headroom allows the iOS 26
        // Liquid Glass selection droplet to morph freely above the bar top edge.
        container.clipsToBounds = true

        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.shadowColor = .clear
        appearance.shadowImage = UIImage()
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.shadowImage = UIImage()
        tabBar.clipsToBounds = false
        tabBar.layer.shadowOpacity = 0
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.delegate = self

        let menuView = PergamenLiquidGlassMoreMenuView(store: moreStore) { [weak self] action in
            self?.channel.invokeMethod("onMenuAction", arguments: ["action": action])
        }
        let host = UIHostingController(rootView: menuView)
        host.view.backgroundColor = .clear
        host.view.isOpaque = false
        host.safeAreaRegions = []
        host.view.translatesAutoresizingMaskIntoConstraints = false
        self.hostingController = host

        container.addSubview(tabBar)
        container.addSubview(host.view)
        container.tabBar = tabBar
        container.moreHostView = host.view

        let barTop = tabBar.topAnchor.constraint(equalTo: container.topAnchor, constant: 14)
        let barBottom = tabBar.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        let moreWidth = host.view.widthAnchor.constraint(equalToConstant: 52)
        let moreHeight = host.view.heightAnchor.constraint(equalToConstant: 52)
        let moreCenterY = host.view.centerYAnchor.constraint(equalTo: tabBar.safeAreaLayoutGuide.centerYAnchor)

        barTop.priority = .defaultHigh
        barBottom.priority = .defaultHigh
        moreHeight.priority = .defaultHigh
        moreCenterY.priority = .defaultHigh
        container.moreCenterYConstraint = moreCenterY

        NSLayoutConstraint.activate([
            tabBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: host.view.leadingAnchor, constant: 10),
            barTop,
            barBottom,
            host.view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            moreWidth,
            moreHeight,
            moreCenterY,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict, initial: true)
        }

        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else {
                result(nil)
                return
            }
            if call.method == "updateConfig" {
                if let dict = call.arguments as? [String: Any] {
                    self.applyConfig(dict, initial: false)
                }
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView {
        return container
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        guard let items = tabBar.items, let idx = items.firstIndex(of: item) else { return }
        currentIndex = idx
        channel.invokeMethod("onTabSelected", arguments: ["index": idx])
    }

    private func applyConfig(_ dict: [String: Any], initial: Bool) {
        let tabs = (dict["tabs"] as? [String]) ?? ["home", "grades", "timetable"]
        let labels = (dict["labels"] as? [String]) ?? tabs
        let selectedIndex = (dict["selectedIndex"] as? NSNumber)?.intValue ?? 0
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false

        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        moreStore.isDark = isDark

        if let tintNumber = dict["tint"] as? NSNumber {
            let uiTint = Self.colorFromARGB(tintNumber.intValue)
            tabBar.tintColor = uiTint
            moreStore.tintColor = Color(uiColor: uiTint)
        }

        if let moreLabel = dict["moreLabel"] as? String, !moreLabel.isEmpty {
            moreStore.moreLabel = moreLabel
        }
        if let userName = dict["userName"] as? String {
            moreStore.userName = userName
        }
        if let profileTitle = dict["profileTitle"] as? String, !profileTitle.isEmpty {
            moreStore.profileTitle = profileTitle
        }
        if let settingsTitle = dict["settingsTitle"] as? String, !settingsTitle.isEmpty {
            moreStore.settingsTitle = settingsTitle
        }
        if let updateTitle = dict["updateTitle"] as? String, !updateTitle.isEmpty {
            moreStore.updateTitle = updateTitle
        }
        if let hasUpdate = (dict["hasUpdate"] as? NSNumber)?.boolValue {
            moreStore.hasUpdate = hasUpdate
        }

        let avatarBase64 = (dict["avatarBase64"] as? String) ?? ""
        if avatarBase64 != lastAvatarBase64 {
            lastAvatarBase64 = avatarBase64
            if !avatarBase64.isEmpty,
               let data = Data(base64Encoded: avatarBase64, options: .ignoreUnknownCharacters),
               let img = UIImage(data: data) {
                moreStore.avatarImage = img
            } else {
                moreStore.avatarImage = nil
            }
        }

        if let rawMorePages = dict["morePages"] as? [[String: Any]] {
            let parsed: [PergamenMorePageItem] = rawMorePages.compactMap { entry in
                guard let id = entry["id"] as? String,
                      let title = entry["title"] as? String else { return nil }
                return PergamenMorePageItem(
                    id: id,
                    title: title,
                    sfSymbol: Self.sfSymbols(for: id).selected
                )
            }
            if moreStore.morePages != parsed {
                moreStore.morePages = parsed
            }
        }

        let needsRebuildItems = initial || tabs != currentTabs || labels != currentLabels
        if needsRebuildItems {
            currentTabs = tabs
            currentLabels = labels
            var builtItems: [UITabBarItem] = []
            for i in 0..<tabs.count {
                let pageId = tabs[i]
                let title = i < labels.count ? labels[i] : pageId
                let syms = Self.sfSymbols(for: pageId)
                let img = UIImage(systemName: syms.unselected)
                let selImg = UIImage(systemName: syms.selected) ?? img
                let item = UITabBarItem(title: title, image: img, selectedImage: selImg)
                item.tag = i
                builtItems.append(item)
            }
            tabBar.items = builtItems
        }

        if let items = tabBar.items, !items.isEmpty {
            let clamped = max(0, min(selectedIndex, items.count - 1))
            if needsRebuildItems || currentIndex != clamped || tabBar.selectedItem == nil {
                currentIndex = clamped
                UIView.performWithoutAnimation {
                    tabBar.selectedItem = items[clamped]
                }
            }
        }
    }

    private static func sfSymbols(for pageId: String) -> (unselected: String, selected: String) {
        switch pageId {
        case "home":
            let day = Calendar.current.component(.day, from: Date())
            let daySym = "\(day).calendar"
            if UIImage(systemName: daySym) != nil {
                return (daySym, daySym)
            }
            return ("calendar", "calendar")
        case "grades":
            return ("graduationcap", "graduationcap.fill")
        case "timetable":
            if UIImage(systemName: "calendar.badge.clock") != nil {
                return ("calendar.badge.clock", "calendar.badge.clock")
            }
            return ("calendar", "calendar")
        case "messages":
            return ("tray", "tray.fill")
        case "absences":
            return ("person.crop.circle.badge.xmark", "person.crop.circle.badge.xmark")
        case "notes":
            return ("note.text", "note.text")
        default:
            return ("circle", "circle.fill")
        }
    }

    fileprivate static func colorFromARGB(_ argb: Int) -> UIColor {
        let u = UInt32(bitPattern: Int32(truncatingIfNeeded: argb))
        let a = CGFloat((u >> 24) & 0xFF) / 255.0
        let r = CGFloat((u >> 16) & 0xFF) / 255.0
        let g = CGFloat((u >> 8) & 0xFF) / 255.0
        let b = CGFloat(u & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
}

// MARK: - iOS 26+ Native Liquid Glass Button, Menu, SegmentedControl, Toggle, Slider, WeekStepper & Surface

final class PergamenGenericFallbackView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel

    init(frame: CGRect, channelName: String, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.container.backgroundColor = .clear
        self.channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
        super.init()
        self.channel.setMethodCallHandler { _, result in result(nil) }
    }

    func view() -> UIView {
        return container
    }
}

// 1. Native SwiftUI Liquid Glass Button (.buttonStyle(.glass) / .buttonStyle(.glassProminent) / .glassEffect)
final class PergamenLiquidGlassButtonFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassButtonPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_button_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassButtonStore: ObservableObject {
    @Published var label: String = ""
    @Published var sfSymbol: String = ""
    @Published var isCircle: Bool = false
    @Published var isCapsule: Bool = true
    @Published var isProminent: Bool = false
    @Published var cornerRadius: CGFloat = 16
    @Published var fontSize: CGFloat = 14
    @Published var iconSize: CGFloat = 16
    @Published var isDark: Bool = false
    @Published var enabled: Bool = true
    @Published var tintColor: Color = .accentColor
    @Published var foregroundColor: Color = .primary
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassButtonSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassButtonStore
    let onTap: () -> Void

    @ViewBuilder
    private var buttonLabel: some View {
        HStack(spacing: (store.label.isEmpty || store.sfSymbol.isEmpty) ? 0 : 5) {
            if !store.sfSymbol.isEmpty {
                Image(systemName: store.sfSymbol)
                    .font(.system(size: store.iconSize, weight: .semibold))
            }
            if !store.label.isEmpty {
                Text(store.label)
                    .font(.system(size: store.fontSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .foregroundStyle(store.isProminent ? Color.white : store.foregroundColor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var body: some View {
        GlassEffectContainer {
            if store.isProminent {
                Button(action: onTap) {
                    buttonLabel
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(
                    store.isCircle
                        ? .circle
                        : (store.isCapsule ? .capsule : .roundedRectangle(radius: store.cornerRadius))
                )
                .disabled(!store.enabled)
                .opacity(store.enabled ? 1.0 : 0.45)
            } else if store.isCircle {
                Button(action: onTap) {
                    buttonLabel
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .disabled(!store.enabled)
                .opacity(store.enabled ? 1.0 : 0.45)
            } else if store.isCapsule {
                Button(action: onTap) {
                    buttonLabel
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .disabled(!store.enabled)
                .opacity(store.enabled ? 1.0 : 0.45)
            } else {
                let shape = RoundedRectangle(cornerRadius: store.cornerRadius, style: .continuous)
                Button(action: onTap) {
                    buttonLabel
                        .padding(.horizontal, 10)
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: shape)
                .disabled(!store.enabled)
                .opacity(store.enabled ? 1.0 : 0.45)
            }
        }
        .tint(store.tintColor)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassButtonPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassButtonStore()
    private var host: UIHostingController<PergamenLiquidGlassButtonSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_button_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()
        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassButtonSwiftUI(store: store) { [weak self] in
            self?.channel.invokeMethod("onTap", arguments: nil)
        }
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        store.label = (dict["label"] as? String) ?? ""
        store.sfSymbol = (dict["sfSymbol"] as? String) ?? ""
        store.isCircle = (dict["isCircle"] as? NSNumber)?.boolValue ?? false
        store.isCapsule = (dict["isCapsule"] as? NSNumber)?.boolValue ?? true
        store.isProminent = (dict["isProminent"] as? NSNumber)?.boolValue ?? false
        if let cr = (dict["cornerRadius"] as? NSNumber)?.doubleValue { store.cornerRadius = CGFloat(cr) }
        if let fs = (dict["fontSize"] as? NSNumber)?.doubleValue { store.fontSize = CGFloat(fs) }
        if let isz = (dict["iconSize"] as? NSNumber)?.doubleValue { store.iconSize = CGFloat(isz) }
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        store.enabled = (dict["enabled"] as? NSNumber)?.boolValue ?? true
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
        if let fg = (dict["foreground"] as? NSNumber)?.intValue {
            store.foregroundColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(fg))
        } else {
            store.foregroundColor = isDark ? .white : .black
        }
    }
}

// 2. Native SwiftUI Liquid Glass Menu (.buttonStyle(.glass))
final class PergamenLiquidGlassMenuFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassMenuPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_menu_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
struct PergamenMenuOptionItem: Identifiable, Equatable {
    let id: String
    let title: String
    let sfSymbol: String
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassPickerStore: ObservableObject {
    @Published var selectedId: String = ""
    @Published var selectedTitle: String = ""
    @Published var iconOnlySymbol: String = ""
    @Published var isCircle: Bool = false
    @Published var options: [PergamenMenuOptionItem] = []
    @Published var isDark: Bool = false
    @Published var tintColor: Color = .accentColor
    @Published var foregroundColor: Color = .primary
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassPickerMenuSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassPickerStore
    let onSelect: (String) -> Void

    @ViewBuilder
    private var menuItems: some View {
        ForEach(store.options) { opt in
            Button {
                onSelect(opt.id)
            } label: {
                if store.iconOnlySymbol.isEmpty && opt.id == store.selectedId {
                    Label(opt.title, systemImage: "checkmark")
                } else if !opt.sfSymbol.isEmpty {
                    Label(opt.title, systemImage: opt.sfSymbol)
                } else {
                    Text(opt.title)
                }
            }
        }
    }

    @ViewBuilder
    private var menuLabel: some View {
        if !store.iconOnlySymbol.isEmpty {
            Image(systemName: store.iconOnlySymbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(store.foregroundColor)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 5) {
                Text(store.selectedTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10.5, weight: .bold))
                    .opacity(0.72)
            }
            .foregroundStyle(store.foregroundColor)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    var body: some View {
        GlassEffectContainer {
            if store.isCircle {
                Menu {
                    menuItems
                } label: {
                    menuLabel
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .menuOrder(.fixed)
            } else {
                Menu {
                    menuItems
                } label: {
                    menuLabel
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .menuOrder(.fixed)
            }
        }
        .tint(store.tintColor)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassMenuPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassPickerStore()
    private var host: UIHostingController<PergamenLiquidGlassPickerMenuSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_menu_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()
        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassPickerMenuSwiftUI(store: store) { [weak self] selectedId in
            self?.channel.invokeMethod("onSelected", arguments: ["id": selectedId])
        }
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        store.selectedId = (dict["selectedId"] as? String) ?? ""
        store.selectedTitle = (dict["selectedTitle"] as? String) ?? ""
        store.iconOnlySymbol = (dict["iconOnlySymbol"] as? String) ?? ""
        store.isCircle = (dict["isCircle"] as? NSNumber)?.boolValue ?? false
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
        if let fg = (dict["foreground"] as? NSNumber)?.intValue {
            store.foregroundColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(fg))
        } else {
            store.foregroundColor = isDark ? .white : .black
        }
        if let rawOpts = dict["options"] as? [[String: Any]] {
            let parsed = rawOpts.compactMap { item -> PergamenMenuOptionItem? in
                guard let id = item["id"] as? String,
                      let title = item["title"] as? String else { return nil }
                let sym = (item["sfSymbol"] as? String) ?? ""
                return PergamenMenuOptionItem(id: id, title: title, sfSymbol: sym)
            }
            if store.options != parsed {
                store.options = parsed
            }
        }
    }
}

// 3. Native SwiftUI iOS 26 Picker(.segmented) + GlassEffectContainer Rich Day Picker
final class PergamenLiquidGlassSegmentedFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassSegmentedPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_segmented_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSegmentedStore: ObservableObject {
    @Published var labels: [String] = []
    @Published var symbols: [String] = []
    @Published var subtitles: [String] = []
    @Published var dots: [Bool] = []
    @Published var selectedIndex: Int = 0
    @Published var isDark: Bool = false
    @Published var tintColor: Color = .accentColor
    @Published var foregroundColor: Color = .primary
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassSegmentedSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassSegmentedStore
    let onChanged: (Int) -> Void

    var body: some View {
        let count = max(store.labels.count, store.symbols.count)
        if count == 0 {
            Color.clear
        } else if !store.subtitles.isEmpty {
            // Rich 2-line Timetable Day Selector inside native GlassEffectContainer
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 4) {
                    ForEach(0..<count, id: \.self) { idx in
                        let isSelected = idx == store.selectedIndex
                        let title = idx < store.labels.count ? store.labels[idx] : ""
                        let sub = idx < store.subtitles.count ? store.subtitles[idx] : ""
                        let hasDot = idx < store.dots.count ? store.dots[idx] : false
                        Button {
                            if store.selectedIndex != idx {
                                store.selectedIndex = idx
                            }
                            onChanged(idx)
                        } label: {
                            VStack(spacing: 1) {
                                if hasDot {
                                    Circle()
                                        .fill(isSelected ? store.tintColor : store.foregroundColor.opacity(0.5))
                                        .frame(width: 4.5, height: 4.5)
                                }
                                Text(title)
                                    .font(.system(size: 16.5, weight: .bold))
                                    .lineLimit(1)
                                if !sub.isEmpty {
                                    Text(sub)
                                        .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                                        .lineLimit(1)
                                }
                            }
                            .foregroundStyle(isSelected ? store.tintColor : store.foregroundColor.opacity(0.76))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(
                            isSelected
                                ? .regular.tint(store.tintColor.opacity(0.24)).interactive()
                                : .clear.interactive(),
                            in: Capsule()
                        )
                    }
                }
                .padding(4)
                .glassEffect(.regular, in: Capsule())
            }
            .tint(store.tintColor)
            .environment(\.colorScheme, store.isDark ? .dark : .light)
        } else {
            // Standard native SwiftUI Picker(.segmented)
            let binding = Binding<Int>(
                get: { max(0, min(store.selectedIndex, count - 1)) },
                set: { newIdx in
                    if store.selectedIndex != newIdx {
                        store.selectedIndex = newIdx
                        onChanged(newIdx)
                    }
                }
            )
            Picker("", selection: binding) {
                ForEach(0..<count, id: \.self) { i in
                    let title = i < store.labels.count ? store.labels[i] : ""
                    let sym = i < store.symbols.count ? store.symbols[i] : ""
                    if title.isEmpty && !sym.isEmpty {
                        Image(systemName: sym).tag(i)
                    } else {
                        Text(title).tag(i)
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .tint(store.tintColor)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.colorScheme, store.isDark ? .dark : .light)
        }
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSegmentedPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassSegmentedStore()
    private var host: UIHostingController<PergamenLiquidGlassSegmentedSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_segmented_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()

        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassSegmentedSwiftUI(store: store) { [weak self] idx in
            self?.channel.invokeMethod("onChanged", arguments: ["index": idx])
        }
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        let labels = (dict["labels"] as? [String]) ?? []
        let symbols = (dict["sfSymbols"] as? [String]) ?? []
        let subtitles = (dict["subtitles"] as? [String]) ?? []
        let dots = (dict["dots"] as? [Bool]) ?? []
        let selectedIndex = (dict["selectedIndex"] as? NSNumber)?.intValue ?? 0
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light

        if store.labels != labels { store.labels = labels }
        if store.symbols != symbols { store.symbols = symbols }
        if store.subtitles != subtitles { store.subtitles = subtitles }
        if store.dots != dots { store.dots = dots }
        if store.selectedIndex != selectedIndex { store.selectedIndex = selectedIndex }

        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
        if let fg = (dict["foreground"] as? NSNumber)?.intValue {
            store.foregroundColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(fg))
        } else {
            store.foregroundColor = isDark ? .white : .black
        }
    }
}

// 4. Native SwiftUI iOS 26 Toggle (Liquid Glass Thumb)
final class PergamenLiquidGlassSwitchFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassSwitchPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_switch_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassToggleStore: ObservableObject {
    @Published var isOn: Bool = false
    @Published var enabled: Bool = true
    @Published var isDark: Bool = false
    @Published var tintColor: Color = .accentColor
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassToggleSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassToggleStore
    let onChanged: (Bool) -> Void

    var body: some View {
        let binding = Binding<Bool>(
            get: { store.isOn },
            set: { newVal in
                if store.isOn != newVal {
                    store.isOn = newVal
                    onChanged(newVal)
                }
            }
        )
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Toggle("", isOn: binding)
                .labelsHidden()
                .tint(store.tintColor)
                .disabled(!store.enabled)
        }
        .padding(.trailing, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSwitchPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassToggleStore()
    private var host: UIHostingController<PergamenLiquidGlassToggleSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_switch_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()

        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassToggleSwiftUI(store: store) { [weak self] val in
            self?.channel.invokeMethod("onChanged", arguments: ["value": val])
        }
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        store.enabled = (dict["enabled"] as? NSNumber)?.boolValue ?? true
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
        let val = (dict["value"] as? NSNumber)?.boolValue ?? false
        if store.isOn != val {
            withAnimation(.snappy(duration: 0.22)) {
                store.isOn = val
            }
        }
    }
}

// 5. Native SwiftUI iOS 26 Slider (Liquid Glass Thumb)
final class PergamenLiquidGlassSliderFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassSliderPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_slider_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSliderStore: ObservableObject {
    @Published var value: Double = 0.5
    @Published var minValue: Double = 0.0
    @Published var maxValue: Double = 1.0
    @Published var step: Double = 0.0
    @Published var isDark: Bool = false
    @Published var enabled: Bool = true
    @Published var tintColor: Color = .accentColor
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassSliderSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassSliderStore
    let onChanged: (Double) -> Void
    let onChangeEnd: (Double) -> Void

    var body: some View {
        let safeMax = max(store.minValue + 0.0001, store.maxValue)
        let binding = Binding<Double>(
            get: { min(max(store.value, store.minValue), safeMax) },
            set: { newVal in
                store.value = newVal
                onChanged(newVal)
            }
        )
        Group {
            if store.step > 0 && store.step <= (safeMax - store.minValue) {
                Slider(
                    value: binding,
                    in: store.minValue...safeMax,
                    step: store.step,
                    onEditingChanged: { editing in
                        if !editing {
                            onChangeEnd(store.value)
                        }
                    }
                )
            } else {
                Slider(
                    value: binding,
                    in: store.minValue...safeMax,
                    onEditingChanged: { editing in
                        if !editing {
                            onChangeEnd(store.value)
                        }
                    }
                )
            }
        }
        .tint(store.tintColor)
        .disabled(!store.enabled)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSliderPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassSliderStore()
    private var host: UIHostingController<PergamenLiquidGlassSliderSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_slider_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()

        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassSliderSwiftUI(
            store: store,
            onChanged: { [weak self] val in
                self?.channel.invokeMethod("onChanged", arguments: ["value": val])
            },
            onChangeEnd: { [weak self] val in
                self?.channel.invokeMethod("onChangeEnd", arguments: ["value": val])
            }
        )
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        store.enabled = (dict["enabled"] as? NSNumber)?.boolValue ?? true
        if let mn = (dict["min"] as? NSNumber)?.doubleValue { store.minValue = mn }
        if let mx = (dict["max"] as? NSNumber)?.doubleValue { store.maxValue = mx }
        if let st = (dict["step"] as? NSNumber)?.doubleValue { store.step = st }
        if let v = (dict["value"] as? NSNumber)?.doubleValue, abs(store.value - v) > 0.0001 {
            store.value = v
        }
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
    }
}

// 6. Native SwiftUI iOS 26 Timetable Week Stepper (< X. hét > inside GlassEffectContainer)
final class PergamenLiquidGlassWeekStepperFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassWeekStepperPlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_week_stepper_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassWeekStepperStore: ObservableObject {
    @Published var title: String = "1. hét"
    @Published var canPrev: Bool = true
    @Published var canNext: Bool = true
    @Published var isDark: Bool = false
    @Published var tintColor: Color = .accentColor
    @Published var foregroundColor: Color = .primary
}

@available(iOS 26.0, *)
struct PergamenLiquidGlassWeekStepperSwiftUI: View {
    @ObservedObject var store: PergamenLiquidGlassWeekStepperStore
    let onAction: (String) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 0) {
                Button {
                    onAction("prev")
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(store.foregroundColor.opacity(store.canPrev ? 1.0 : 0.32))
                        .frame(width: 40, height: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!store.canPrev)

                Button {
                    onAction("current")
                } label: {
                    Text(store.title)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(store.foregroundColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, maxHeight: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    onAction("next")
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(store.foregroundColor.opacity(store.canNext ? 1.0 : 0.32))
                        .frame(width: 40, height: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!store.canNext)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
        .tint(store.tintColor)
        .environment(\.colorScheme, store.isDark ? .dark : .light)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassWeekStepperPlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let store = PergamenLiquidGlassWeekStepperStore()
    private var host: UIHostingController<PergamenLiquidGlassWeekStepperSwiftUI>?

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_week_stepper_\(viewId)",
            binaryMessenger: messenger
        )
        super.init()

        container.backgroundColor = .clear
        container.clipsToBounds = false

        let root = PergamenLiquidGlassWeekStepperSwiftUI(store: store) { [weak self] act in
            self?.channel.invokeMethod("onAction", arguments: ["action": act])
        }
        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        hc.view.isOpaque = false
        hc.view.clipsToBounds = false
        hc.safeAreaRegions = []
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        self.host = hc
        container.addSubview(hc.view)

        let top = hc.view.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = hc.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        store.title = (dict["title"] as? String) ?? "1. hét"
        store.canPrev = (dict["canPrev"] as? NSNumber)?.boolValue ?? true
        store.canNext = (dict["canNext"] as? NSNumber)?.boolValue ?? true
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        store.isDark = isDark
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            store.tintColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(t))
        }
        if let fg = (dict["foreground"] as? NSNumber)?.intValue {
            store.foregroundColor = Color(uiColor: PergamenLiquidGlassNavbarView.colorFromARGB(fg))
        } else {
            store.foregroundColor = isDark ? .white : .black
        }
    }
}

// 7. Native UIKit iOS 26 UIGlassEffect Surface Backdrop
final class PergamenLiquidGlassSurfaceFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        if #available(iOS 26.0, *) {
            return PergamenLiquidGlassSurfacePlatformView(frame: frame, viewId: viewId, args: args, messenger: messenger)
        }
        return PergamenGenericFallbackView(frame: frame, channelName: "app.pergamen.students/liquid_glass_surface_\(viewId)", messenger: messenger)
    }
}

@available(iOS 26.0, *)
final class PergamenLiquidGlassSurfacePlatformView: NSObject, FlutterPlatformView {
    private let container: UIView
    private let channel: FlutterMethodChannel
    private let effectView: UIVisualEffectView

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.container = UIView(frame: frame)
        self.channel = FlutterMethodChannel(
            name: "app.pergamen.students/liquid_glass_surface_\(viewId)",
            binaryMessenger: messenger
        )
        let glass = UIGlassEffect(style: .regular)
        self.effectView = UIVisualEffectView(effect: glass)
        super.init()

        container.backgroundColor = .clear
        container.isUserInteractionEnabled = false
        effectView.isUserInteractionEnabled = false
        effectView.translatesAutoresizingMaskIntoConstraints = false
        effectView.layer.cornerCurve = .continuous
        effectView.clipsToBounds = true
        container.addSubview(effectView)

        let top = effectView.topAnchor.constraint(equalTo: container.topAnchor)
        let bottom = effectView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        top.priority = .defaultHigh
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            effectView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            effectView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            top,
            bottom,
        ])

        if let dict = args as? [String: Any] {
            applyConfig(dict)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            if call.method == "updateConfig", let dict = call.arguments as? [String: Any] {
                self?.applyConfig(dict)
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView { return container }

    private func applyConfig(_ dict: [String: Any]) {
        let isDark = (dict["isDark"] as? NSNumber)?.boolValue ?? false
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        let interactive = (dict["interactive"] as? NSNumber)?.boolValue ?? false
        let isClear = (dict["isClear"] as? NSNumber)?.boolValue ?? false
        let radius = CGFloat((dict["cornerRadius"] as? NSNumber)?.doubleValue ?? 20.0)
        effectView.layer.cornerRadius = radius
        let glass = UIGlassEffect(style: isClear ? .clear : .regular)
        glass.isInteractive = interactive
        if let t = (dict["tint"] as? NSNumber)?.intValue {
            glass.tintColor = PergamenLiquidGlassNavbarView.colorFromARGB(t)
        }
        effectView.effect = glass
    }
}
