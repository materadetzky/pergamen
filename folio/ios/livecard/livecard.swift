import ActivityKit
import Security
import WidgetKit
import SwiftUI

@main
struct Widgets: WidgetBundle {
  var body: some Widget {
      if #available(iOS 16.2, *) {
          LiveCardWidget()
      }
      PergamenHomeScreenWidget()
  }
}

// text contrast background
extension Text {
    func getContrastText(backgroundColor: Color) -> some View {
        var r, g, b, a: CGFloat
        (r, g, b, a) = (0, 0, 0, 0)
        UIColor(backgroundColor).getRed(&r, green: &g, blue: &b, alpha: &a)
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return  luminance < 0.6 ? self.foregroundColor(.white) : self.foregroundColor(.black)
    }
}

// Color Converter
extension Color {
    init(hex: String, alpha: Double = 1.0) {
        var hexValue = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if hexValue.hasPrefix("#") {
            hexValue.remove(at: hexValue.startIndex)
        }

        var rgbValue: UInt64 = 0
        Scanner(string: hexValue).scanHexInt64(&rgbValue)

        let red = Double((rgbValue & 0xFF0000) >> 16) / 255.0
        let green = Double((rgbValue & 0x00FF00) >> 8) / 255.0
        let blue = Double(rgbValue & 0x0000FF) / 255.0

        self.init(
            .sRGB,
            red: red,
            green: green,
            blue: blue,
            opacity: alpha
        )
    }
}

struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<LiveActivitiesAppAttributes>

    private var isExpired: Bool {
        context.state.endDate <= Date()
    }

    private var hasNextLesson: Bool {
        !context.state.nextSubject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var nextLessonLine: String {
        if context.state.nextRoom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return context.state.nextSubject
        }

        return "\(context.state.nextSubject) - \(context.state.nextRoom)"
    }

    private var countdownFont: Font {
        // h:mm:ss needs more space than mm:ss
        let remaining = max(0, context.state.endDate.timeIntervalSinceNow)
        return remaining >= 3600 ? .title3 : .title2
    }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            // Ikon
            Image(systemName: context.state.icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 28, height: 28)
                .padding(.leading, 16)

            VStack(alignment: .leading, spacing: 3) {
                // Jelenlegi óra
                if context.state.title.contains("Az első órádig") {
                    Text(context.state.title)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(2)
                } else if context.state.title == "Szünet" {
                    Text(context.state.title)
                        .font(.system(size: 15, weight: .bold))
                } else {
                    Text("\(context.state.index) \(context.state.title) - \(context.state.subtitle)")
                        .font(.system(size: 15, weight: .bold))
                        .lineLimit(2)
                }

                // Leírás
                if !context.state.description.isEmpty {
                    Text(context.state.description)
                        .font(.system(size: 13))
                        .lineLimit(2)
                        .foregroundStyle(.secondary)
                }

                // Következő óra
                if hasNextLesson {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(nextLessonLine)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Ez az utolsó óra! Kitartást!")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .layoutPriority(0)

            Spacer(minLength: 4)

            // Visszaszámláló
            if isExpired {
                Text("Vége")
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 86, maxWidth: 100, alignment: .trailing)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)
                    .padding(.trailing, 16)
            } else {
                Text(timerInterval: context.state.date, countsDown: true)
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 86, maxWidth: 100, alignment: .trailing)
                    .font(countdownFont)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)
                    .padding(.trailing, 16)
            }
        }
//        .activityBackgroundTint(
//            context.state.color != "#676767"
//            ? Color(hex: context.state.color)
//            : Color.clear
//        )
        .activityBackgroundTint(
          Color.clear
        )
        .foregroundStyle(Color(hex: context.state.color))
    }
}

@available(iOSApplicationExtension 16.2, *)
struct LiveCardWidget: Widget {
    var body: some WidgetConfiguration {
        /// Live Activity Notification
        ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
            /// Dynamic Island
        } dynamicIsland: { context in

            /// Expanded
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack {
                        Spacer()
                        ProgressView(
                            timerInterval: context.state.date,
                            countsDown: true,
                            label: {
                                Image(systemName: context.state.icon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: CGFloat(32), height: CGFloat(32))
                            },
                            currentValueLabel: {
                                Image(systemName: context.state.icon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: CGFloat(32), height: CGFloat(32))
                            }
                        ).progressViewStyle(.circular)
                    }
                }
              DynamicIslandExpandedRegion(.center) {
                VStack(alignment: .center) {
                  // Első óra előtti expanded DynamicIsland
                  if(context.state.title.contains("Az első órádig")) {
                    Text("Az első órád:")
                      .font(.body)
                      .bold()
                      .padding(.trailing, -15)
                    MultilineTextView(text: "\(context.state.nextSubject)", limit: 25)
                      .font(.body)
                      .padding(.trailing, -25)
                    
                    Text("Ebben a teremben:")
                      .font(.body)
                      .bold()
                      .padding(.leading, 15)
                    Text(context.state.nextRoom)
                      .font(.body)
                      .padding(.leading, 15)
                  } else if(context.state.title == "Szünet") {
                    // Amikor szünet van, expanded DynamicIsland
                    Text(context.state.title)
                      .lineLimit(1)
                      .font(.body)
                      .bold()
                      .padding(.leading, 15)
                    
                    Spacer(minLength: 5)
                    Text("Következő óra és terem:")
                      .font(.system(size: 13))
                      .padding(.leading, 25)
                    Text(context.state.nextSubject)
                      .font(.caption)
                      .padding(.leading, 15)
                    Text(context.state.nextRoom)
                      .font(.caption2)
                      .padding(.leading, 15)
                    
                  } else {
                    // Amikor óra van, expanded DynamicIsland
                    MultilineTextView(text: "\(context.state.index) \(context.state.title) - \(context.state.subtitle)", limit: 25)
                      .lineLimit(1)
                      .font(.body)
                      .bold()
                      .padding(.trailing, -35)
                    
                    Spacer(minLength: 2)
                    
                    if(!context.state.nextSubject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                      Text("Következő óra és terem:")
                        .font(.system(size: 14))
                        .padding(.trailing, -45)
                      Spacer(minLength: 2)

                      let nextLessonLine = context.state.nextRoom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? context.state.nextSubject
                        : "\(context.state.nextSubject) - \(context.state.nextRoom)"

                      Text(nextLessonLine)
                        .modifier(DynamicFontSizeModifier(text: nextLessonLine))
                        .padding(.trailing, 35)
                    } else {
                      Text("Ez az utolsó óra! Kitartást!")
                        .font(.system(size: 14))
                        .padding(.trailing, -30)
                    }
                  }
                  
                  
                }.padding(EdgeInsets(top: 0.0, leading: 5.0, bottom: 0.0, trailing: 0.0))
                
              }

                /// Compact
        } compactLeading: {
                  Image(systemName: context.state.icon)
            }
        compactTrailing: {
            if context.state.endDate <= Date() {
                Text("Vége")
                    .multilineTextAlignment(.center)
                    .frame(width: 52)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text(timerInterval: context.state.date, countsDown: true)
                    .multilineTextAlignment(.center)
                    .frame(width: 52)
                    .font(.caption2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            /// Collapsed
        } minimal: {
            VStack(alignment: .center, content: {
                ProgressView(
                    timerInterval: context.state.date,
                    countsDown: true,
                    label: {
                        Image(systemName: context.state.icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: CGFloat(12), height: CGFloat(12))
                    },
                    currentValueLabel: {
                        Image(systemName: context.state.icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: CGFloat(12), height: CGFloat(12))
                    }
                ).progressViewStyle(.circular)
            })
        }
        .keylineTint(
            context.state.color != "#676767"
            ? Color(hex: context.state.color)
            : Color.clear
           )
        }
    }
}

struct MultilineTextView: View {
    var text: String
    var limit: Int = 20 // default is 20 character

    var body: some View {
        let words = text.split(separator: " ")
        var currentLine = ""
        var lines: [String] = []

        for word in words {
            if (currentLine.count + word.count + 1) > limit {
                lines.append(currentLine)
                currentLine = ""
            }
            if !currentLine.isEmpty {
                currentLine += " "
            }
            currentLine += word
        }
        if !currentLine.isEmpty {
            lines.append(currentLine)
        }

        return VStack(alignment: .center) {
            ForEach(lines, id: \.self) { line in
                Text(line)
            }
          Spacer(minLength: 1)
        }
    }
}

struct DynamicFontSizeModifier: ViewModifier {
    var text: String

    func body(content: Content) -> some View {
        content
            .font(.system(size: fontSize(for: text)))
    }

    private func fontSize(for text: String) -> CGFloat {
        let length = text.count
        if length < 10 {
            return 12
        } else if length < 20 {
            return 12
        } else {
            return 11
        }
    }
}

struct LiveCardWidget_Previews: PreviewProvider {

    static let attributes = LiveActivitiesAppAttributes()
    
    static let duringLessonExmaple = LiveActivitiesAppAttributes.ContentState(
      color: "#FF5733",
      icon: "bell",
      index: "1.",
      title: "Math Class",
      subtitle: "101",
      description: "Algebra lesson",
      startDate: Date(),
      endDate: Date().addingTimeInterval(3000),
      date: Date()...Date().addingTimeInterval(3000), // 50 minutes later
      nextSubject: "Physics",
      nextRoom: "102"
    )
  
    static let inBreak = LiveActivitiesAppAttributes.ContentState(
      color: "#FF5733",
      icon: "house",
      index: "",
      title: "Szünet",
      subtitle: "Menj a(z) 122 terembe.",
      description: "",
      startDate: Date(),
      endDate: Date().addingTimeInterval(3000),
      date: Date()...Date().addingTimeInterval(3000), // 50 minutes later
      nextSubject: "Physics",
      nextRoom: "122"
    )
  
    static let lastLesson = LiveActivitiesAppAttributes.ContentState(
      color: "#00ff00",
      icon: "bell",
      index: "6.",
      title: "Math Class",
      subtitle: "",
      description: "Lorem Ipsum",
      startDate: Date(),
      endDate: Date().addingTimeInterval(3000),
      date: Date()...Date().addingTimeInterval(3000), // 50 minutes later
      nextSubject: "",
      nextRoom: ""
    )

    static var previews: some View {
      // Dynamic Island Compact
      Group {
        attributes
          .previewContext(duringLessonExmaple, viewKind: .dynamicIsland(.compact))
          .previewDisplayName("During Lesson")
        attributes
          .previewContext(inBreak, viewKind: .dynamicIsland(.compact))
          .previewDisplayName("In Break")
        attributes
          .previewContext(lastLesson, viewKind: .dynamicIsland(.compact))
          .previewDisplayName("During Last Lesson")
      }
    }
    
}

// MARK: - Pergamen Multi-Size Home Screen Widgets (Small, Medium, Large + iOS 26 Liquid Glass)

private func discoverWidgetAppGroups() -> [String] {
    var result: [String] = []
    func add(_ gid: String) {
        let trimmed = gid.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !result.contains(trimmed) {
            result.append(trimmed)
        }
    }

    let bundleURL = Bundle.main.bundleURL
    var candidateBundles: [URL] = [bundleURL]
    if bundleURL.pathExtension == "appex" {
        let parentApp = bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        if parentApp.pathExtension == "app" {
            candidateBundles.append(parentApp)
        }
    }

    for bURL in candidateBundles {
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

        let infoURL = bURL.appendingPathComponent("Info.plist")
        if let infoData = try? Data(contentsOf: infoURL),
           let infoDict = (try? PropertyListSerialization.propertyList(from: infoData, options: [], format: nil)) as? [String: Any],
           let altGroups = infoDict["ALTApplicationGroups"] as? [String] {
            for g in altGroups { add(g) }
        }
    }

    if let altGroups = Bundle.main.object(forInfoDictionaryKey: "ALTApplicationGroups") as? [String] {
        for g in altGroups { add(g) }
    }

    if var bid = Bundle.main.bundleIdentifier, !bid.isEmpty {
        if bid.hasSuffix(".livecard") {
            bid = String(bid.dropLast(".livecard".count))
        }
        add("group.\(bid)")
    }
    add("group.app.pergamen.students")
    return result
}

private func discoverWidgetSharedKeychainGroups() -> [String] {
    var result: [String] = []
    func add(_ g: String) {
        let trimmed = g.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !trimmed.contains("*") && !result.contains(trimmed) {
            result.append(trimmed)
        }
    }

    var baseBid = Bundle.main.bundleIdentifier ?? "app.pergamen.students"
    if baseBid.hasSuffix(".livecard") {
        baseBid = String(baseBid.dropLast(".livecard".count))
    }

    let bundleURL = Bundle.main.bundleURL
    var candidateBundles: [URL] = [bundleURL]
    if bundleURL.pathExtension == "appex" {
        let parentApp = bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        if parentApp.pathExtension == "app" {
            // Prioritize parent Runner.app provisioning profile first
            candidateBundles.insert(parentApp, at: 0)
        }
    }

    for bURL in candidateBundles {
        let provURL = bURL.appendingPathComponent("embedded.mobileprovision")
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
                if var appId = ent["application-identifier"] as? String, !appId.isEmpty {
                    if teamPrefix.isEmpty, let dot = appId.firstIndex(of: ".") {
                        teamPrefix = String(appId[..<dot])
                    }
                    if appId.hasSuffix(".livecard") {
                        let parentAppId = String(appId.dropLast(".livecard".count))
                        add(parentAppId)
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
                            if g.hasSuffix(".livecard") {
                                add(String(g.dropLast(".livecard".count)))
                            }
                            add(g)
                        }
                    }
                }
            }
        }
    }
    return result
}

private func readWidgetKeychainPayloads() -> [String] {
    var out: [String] = []
    let groups = discoverWidgetSharedKeychainGroups()
    var targets: [String?] = groups.map { Optional($0) }
    targets.append(nil)

    for group in targets {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "app.pergamen.widget.shared",
            kSecAttrAccount as String: "payload_json",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        if let g = group {
            query[kSecAttrAccessGroup as String] = g
        }
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data,
           let str = String(data: data, encoding: .utf8),
           !str.isEmpty {
            out.append(str)
        }
    }
    return out
}

struct PergamenWidgetRowData: Identifiable {
    let id = UUID()
    let badge: String
    let title: String
    let subtitle: String
    let badgeHex: String
    let highlight: Bool
    let cancelled: Bool
}

struct PergamenWidgetPayloadData {
    var mode: String = "timetable"
    var iosLiquidGlass: Bool = false
    var isDark: Bool = true
    var accentHex: String = "#3B82F6"
    var headerTitle: String = "Órarend"
    var primaryStat: String = "—"
    var secondaryStat: String = ""
    var emptyMessage: String = "Nyisd meg a Pergament a szinkronizáláshoz"
    var rows: [PergamenWidgetRowData] = []
    var graphPoints: [Double] = []

    static func load() -> PergamenWidgetPayloadData {
        var candidates: [String] = []
        let groupIds = discoverWidgetAppGroups()

        // 1. Check shared App Group container files
        for gid in groupIds {
            if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gid) {
                let fileURL = containerURL.appendingPathComponent("pergamen_widget_payload.json")
                if let data = try? Data(contentsOf: fileURL),
                   let str = String(data: data, encoding: .utf8),
                   !str.isEmpty {
                    candidates.append(str)
                }
            }
        }

        // 2. Check Shared Team Keychain (works even when free Apple ID sideloaders strip App Groups!)
        candidates.append(contentsOf: readWidgetKeychainPayloads())

        // 3. Check shared UserDefaults suites across all candidate App Groups
        for gid in groupIds {
            if let str = UserDefaults(suiteName: gid)?.string(forKey: "pergamen_widget_payload"),
               !str.isEmpty {
                candidates.append(str)
            }
        }

        // 4. Last-resort standard UserDefaults
        if let stdStr = UserDefaults.standard.string(forKey: "pergamen_widget_payload"),
           !stdStr.isEmpty {
            candidates.append(stdStr)
        }

        var bestDict: [String: Any]? = nil
        var bestEpoch: Int64 = -1
        for candidate in candidates {
            if let data = candidate.data(using: .utf8),
               let parsed = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                let epoch = (parsed["updatedAtEpoch"] as? NSNumber)?.int64Value ?? 0
                if bestDict == nil || epoch >= bestEpoch {
                    bestDict = parsed
                    bestEpoch = epoch
                }
            }
        }

        guard let dict = bestDict else {
            return PergamenWidgetPayloadData()
        }

        var out = PergamenWidgetPayloadData()
        out.mode = (dict["mode"] as? String) ?? "timetable"
        out.iosLiquidGlass = (dict["iosLiquidGlass"] as? Bool) ?? false
        out.isDark = (dict["isDark"] as? Bool) ?? true
        out.accentHex = (dict["accentHex"] as? String) ?? "#3B82F6"
        out.headerTitle = (dict["headerTitle"] as? String) ?? "Pergamen"
        let labels = (dict["labels"] as? [String: String]) ?? [:]
        out.emptyMessage = labels["no_data"] ?? "Nincs adat"

        switch out.mode {
        case "avg_grades":
            if let ag = dict["avgGrades"] as? [String: Any] {
                let overall = (ag["overall"] as? NSNumber)?.doubleValue ?? 0
                let classAvg = (ag["classAvg"] as? NSNumber)?.doubleValue ?? 0
                out.primaryStat = overall > 0 ? String(format: "%.2f", overall) : "—"
                if classAvg > 0 {
                    out.secondaryStat = "\(labels["class_avg"] ?? "Osztály"): \(String(format: "%.2f", classAvg))"
                }
                if let subjs = ag["subjects"] as? [[String: Any]] {
                    out.rows = subjs.map { s in
                        let avg = (s["avg"] as? NSNumber)?.doubleValue ?? 0
                        return PergamenWidgetRowData(
                            badge: String(format: "%.2f", avg),
                            title: (s["name"] as? String) ?? "",
                            subtitle: "",
                            badgeHex: (s["colorHex"] as? String) ?? out.accentHex,
                            highlight: false,
                            cancelled: false
                        )
                    }
                }
            }
        case "avg_grades_graph":
            if let ag = dict["avgGraph"] as? [String: Any] {
                let cur = (ag["current"] as? NSNumber)?.doubleValue ?? 0
                out.primaryStat = cur > 0 ? String(format: "%.2f", cur) : "—"
                out.graphPoints = ((ag["points"] as? [NSNumber]) ?? []).map { $0.doubleValue }
            }
        case "subject_grades":
            if let sg = dict["subjectGrades"] as? [String: Any] {
                let avg = (sg["subjectAvg"] as? NSNumber)?.doubleValue ?? 0
                out.secondaryStat = avg > 0 ? String(format: "%.2f", avg) : ""
                if let list = sg["grades"] as? [[String: Any]] {
                    out.rows = list.map { g in
                        PergamenWidgetRowData(
                            badge: (g["text"] as? String) ?? "",
                            title: (g["title"] as? String) ?? "",
                            subtitle: (g["date"] as? String) ?? "",
                            badgeHex: (g["colorHex"] as? String) ?? out.accentHex,
                            highlight: false,
                            cancelled: false
                        )
                    }
                }
            }
        case "subject_grades_graph":
            if let sg = dict["subjectGrades"] as? [String: Any] {
                let avg = (sg["subjectAvg"] as? NSNumber)?.doubleValue ?? 0
                out.primaryStat = avg > 0 ? String(format: "%.2f", avg) : "—"
                out.graphPoints = ((sg["graphPoints"] as? [NSNumber]) ?? []).map { $0.doubleValue }
            }
        case "upcoming_tests":
            out.emptyMessage = labels["no_tests"] ?? "Nincs közelgő számonkérés"
            if let list = dict["upcomingTests"] as? [[String: Any]] {
                out.rows = list.map { t in
                    PergamenWidgetRowData(
                        badge: (t["date"] as? String) ?? "",
                        title: (t["subject"] as? String) ?? "",
                        subtitle: (t["title"] as? String) ?? "",
                        badgeHex: out.accentHex,
                        highlight: false,
                        cancelled: false
                    )
                }
            }
        case "recent_messages":
            if let list = dict["recentMessages"] as? [[String: Any]] {
                out.rows = list.map { m in
                    PergamenWidgetRowData(
                        badge: (m["date"] as? String) ?? "",
                        title: (m["subject"] as? String) ?? "",
                        subtitle: (m["sender"] as? String) ?? "",
                        badgeHex: out.accentHex,
                        highlight: false,
                        cancelled: false
                    )
                }
            }
        case "recent_absences":
            if let ra = dict["recentAbsences"] as? [String: Any] {
                let absC = (ra["absencesCount"] as? NSNumber)?.intValue ?? 0
                let missC = (ra["missesCount"] as? NSNumber)?.intValue ?? 0
                out.secondaryStat = "\(absC) \(labels["absences_short"] ?? "hiányzás") • \(missC) \(labels["misses_short"] ?? "hiány")"
                if let list = ra["items"] as? [[String: Any]] {
                    out.rows = list.map { i in
                        PergamenWidgetRowData(
                            badge: (i["badge"] as? String) ?? "",
                            title: (i["subject"] as? String) ?? "",
                            subtitle: (i["date"] as? String) ?? "",
                            badgeHex: (i["colorHex"] as? String) ?? "#F59E0B",
                            highlight: false,
                            cancelled: false
                        )
                    }
                }
            }
        default: // timetable
            out.emptyMessage = labels["no_lessons"] ?? "Nincs tanóra"
            if let tt = dict["timetable"] as? [String: Any],
               let list = tt["lessons"] as? [[String: Any]] {
                out.rows = list.map { l in
                    let room = (l["room"] as? String) ?? ""
                    let time = (l["time"] as? String) ?? ""
                    let sub = room.isEmpty ? time : "\(time) • \(room)"
                    return PergamenWidgetRowData(
                        badge: (l["num"] as? String) ?? "•",
                        title: (l["subject"] as? String) ?? "",
                        subtitle: sub,
                        badgeHex: out.accentHex,
                        highlight: (l["isCurrent"] as? Bool) ?? false,
                        cancelled: (l["cancelled"] as? Bool) ?? false
                    )
                }
            }
        }
        return out
    }
}

struct PergamenHomeEntry: TimelineEntry {
    let date: Date
    let payload: PergamenWidgetPayloadData
}

struct PergamenHomeTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PergamenHomeEntry {
        PergamenHomeEntry(date: Date(), payload: PergamenWidgetPayloadData.load())
    }

    func getSnapshot(in context: Context, completion: @escaping (PergamenHomeEntry) -> Void) {
        completion(PergamenHomeEntry(date: Date(), payload: PergamenWidgetPayloadData.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PergamenHomeEntry>) -> Void) {
        let entry = PergamenHomeEntry(date: Date(), payload: PergamenWidgetPayloadData.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct PergamenSparklineView: View {
    let points: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let pts = points.count >= 2 ? points : [4.0, 4.2, 4.4]
            let rawMin = pts.min() ?? 1.0
            let rawMax = pts.max() ?? 5.0
            let minV = max(1.0, rawMin - 0.25)
            let maxV = max(minV + 0.3, min(5.1, rawMax + 0.25))
            let w = geo.size.width
            let h = geo.size.height

            let coords: [CGPoint] = pts.enumerated().map { idx, val in
                let x = (CGFloat(idx) / CGFloat(max(1, pts.count - 1))) * w
                let norm = CGFloat((val - minV) / (maxV - minV))
                let y = h - norm * max(4, h - 10) - 5
                return CGPoint(x: x, y: y)
            }

            ZStack {
                Path { path in
                    guard let first = coords.first, let last = coords.last else { return }
                    path.move(to: first)
                    for i in 0..<(coords.count - 1) {
                        let p0 = coords[i]
                        let p1 = coords[i + 1]
                        let midX = (p0.x + p1.x) / 2
                        path.addCurve(to: p1, control1: CGPoint(x: midX, y: p0.y), control2: CGPoint(x: midX, y: p1.y))
                    }
                    path.addLine(to: CGPoint(x: last.x, y: h))
                    path.addLine(to: CGPoint(x: first.x, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.34), color.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    guard let first = coords.first else { return }
                    path.move(to: first)
                    for i in 0..<(coords.count - 1) {
                        let p0 = coords[i]
                        let p1 = coords[i + 1]
                        let midX = (p0.x + p1.x) / 2
                        path.addCurve(to: p1, control1: CGPoint(x: midX, y: p0.y), control2: CGPoint(x: midX, y: p1.y))
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                if let last = coords.last {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                        .position(last)
                }
            }
        }
    }
}

struct PergamenHomeWidgetView: View {
    let entry: PergamenHomeEntry
    @Environment(\.widgetFamily) private var family

    private var maxRows: Int {
        switch family {
        case .systemSmall:
            return entry.payload.mode == "avg_grades" ? 2 : 2
        case .systemMedium:
            return entry.payload.mode == "avg_grades" ? 2 : 3
        case .systemLarge, .systemExtraLarge:
            return entry.payload.mode == "avg_grades" ? 5 : 6
        @unknown default:
            return 3
        }
    }

    private var accent: Color {
        Color(hex: entry.payload.accentHex)
    }

    private var isGraphMode: Bool {
        entry.payload.mode == "avg_grades_graph" || entry.payload.mode == "subject_grades_graph"
    }

    @ViewBuilder
    private func rowContainer<Content: View>(highlight: Bool, @ViewBuilder content: () -> Content) -> some View {
        if #available(iOS 26.0, *), entry.payload.iosLiquidGlass {
            if highlight {
                content()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .glassEffect(.regular.tint(accent.opacity(0.28)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                content()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        } else if highlight {
            content()
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            content()
                .padding(.vertical, 1)
        }
    }
    @ViewBuilder
    private func badgePill(text: String, hex: String) -> some View {
        let c = Color(hex: hex)
        if #available(iOS 26.0, *), entry.payload.iosLiquidGlass {
            Text(text)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(c)
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .glassEffect(.regular, in: Capsule())
        } else {
            Text(text)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(c)
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(c.opacity(0.18), in: Capsule())
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        let p = entry.payload
        VStack(alignment: .leading, spacing: 6) {
            // Header
            HStack(spacing: 5) {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                Text(p.headerTitle.uppercased())
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if !p.secondaryStat.isEmpty && family != .systemSmall && p.mode != "avg_grades" {
                    Text(p.secondaryStat)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if isGraphMode {
                Text(p.primaryStat)
                    .font(.system(size: family == .systemSmall ? 24 : 28, weight: .heavy))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                PergamenSparklineView(points: p.graphPoints, color: accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if p.mode == "avg_grades" {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(p.primaryStat)
                        .font(.system(size: family == .systemSmall ? 26 : 30, weight: .heavy))
                        .foregroundStyle(accent)
                    if !p.secondaryStat.isEmpty && family != .systemSmall {
                        Text(p.secondaryStat)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                ForEach(Array(p.rows.prefix(maxRows))) { row in
                    HStack(spacing: 6) {
                        Text(row.title)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        badgePill(text: row.badge, hex: row.badgeHex)
                    }
                }
            } else if p.rows.isEmpty {
                Spacer()
                Text(p.emptyMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                Spacer(minLength: 0)
                ForEach(Array(p.rows.prefix(maxRows))) { row in
                    rowContainer(highlight: row.highlight) {
                        HStack(spacing: 7) {
                            badgePill(text: row.badge, hex: row.badgeHex)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.title)
                                    .font(.system(size: 12.2, weight: row.highlight ? .heavy : .semibold))
                                    .strikethrough(row.cancelled)
                                    .foregroundStyle(row.cancelled ? .secondary : .primary)
                                    .lineLimit(1)
                                if !row.subtitle.isEmpty && (family != .systemSmall || p.rows.count <= 2) {
                                    Text(row.subtitle)
                                        .font(.system(size: 10.2, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    var body: some View {
        if #available(iOS 26.0, *), entry.payload.iosLiquidGlass {
            GlassEffectContainer {
                contentBody
            }
            .containerBackground(for: .widget) {
                ZStack {
                    LinearGradient(
                        colors: [
                            accent.opacity(entry.payload.isDark ? 0.24 : 0.18),
                            Color.white.opacity(entry.payload.isDark ? 0.05 : 0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
        } else if #available(iOS 17.0, *) {
            contentBody
                .environment(\.colorScheme, entry.payload.isDark ? .dark : .light)
                .containerBackground(for: .widget) {
                    entry.payload.isDark
                        ? Color(red: 0.07, green: 0.09, blue: 0.11)
                        : Color(red: 0.96, green: 0.97, blue: 0.99)
                }
        } else {
            contentBody
                .padding(14)
                .background(
                    entry.payload.isDark
                        ? Color(red: 0.07, green: 0.09, blue: 0.11)
                        : Color(red: 0.96, green: 0.97, blue: 0.99)
                )
        }
    }
}

struct PergamenHomeScreenWidget: Widget {
    let kind: String = "PergamenHomeScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PergamenHomeTimelineProvider()) { entry in
            PergamenHomeWidgetView(entry: entry)
        }
        .configurationDisplayName("Pergamen")
        .description("Órarend, átlagok, grafikonok, számonkérések, üzenetek és hiányzások.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
