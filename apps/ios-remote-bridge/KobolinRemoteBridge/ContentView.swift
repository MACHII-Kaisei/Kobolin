import SwiftUI

private enum AppScreen {
    case home
    case settings
}

private enum Theme {
    static let bgTop = Color(red: 0.99, green: 0.99, blue: 0.98)
    static let bgBottom = Color(red: 0.94, green: 0.96, blue: 0.99)
    static let wash = Color(red: 0.90, green: 0.42, blue: 0.36).opacity(0.12)

    static let textPrimary = Color(red: 0.10, green: 0.11, blue: 0.14)
    static let textSecondary = Color(red: 0.41, green: 0.43, blue: 0.50)
    static let textTertiary = Color(red: 0.58, green: 0.60, blue: 0.66)

    static let accentLight = Color(red: 0.84, green: 0.42, blue: 0.35)
    static let accent = Color(red: 0.76, green: 0.30, blue: 0.24)
    static let accentDeep = Color(red: 0.52, green: 0.18, blue: 0.16)
    static let bleWire = Color(red: 0.24, green: 0.42, blue: 0.78)
    static let linkOk = Color(red: 0.14, green: 0.55, blue: 0.42)

    static let surface = Color.white.opacity(0.72)
    static let surfaceStrong = Color.white.opacity(0.93)
    static let hairline = Color.black.opacity(0.085)
    static let hairlineSoft = Color.black.opacity(0.05)
}


struct ContentView: View {
    @StateObject private var viewModel = BridgeViewModel()
    @State private var selectedScreen: AppScreen = .home
    @State private var shakeToken = 0
    @State private var developerMode = false
    @State private var settingsLongPressProgress = false
    @State private var suppressNextSettingsTap = false
    @State private var showNotificationBubble = false

    var body: some View {
        ZStack {
            background

            Group {
                switch selectedScreen {
                case .home:
                    homeScreen
                case .settings:
                    settingsScreen
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .preferredColorScheme(.light)
        .onAppear {
            viewModel.start()
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.bgTop, Theme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Theme.wash, Color.clear],
                center: UnitPoint(x: 0.47, y: -0.04),
                startRadius: 30,
                endRadius: 400
            )
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }

    private var homeScreen: some View {
        GeometryReader { proxy in
            let horizontalPadding: CGFloat = 24
            let contentWidth = proxy.size.width - horizontalPadding * 2
            let topPadding: CGFloat = proxy.size.height < 720 ? 26 : 38
            let verticalGap: CGFloat = proxy.size.height < 720 ? 8 : 12
            let tapHeight: CGFloat = proxy.size.height < 720 ? 52 : 58
            let headerApprox: CGFloat = 78
            let fixedHeight = topPadding + headerApprox + tapHeight + verticalGap * 2 + 8
            let stageHeight = max(245, proxy.size.height - fixedHeight)

            VStack(alignment: .leading, spacing: verticalGap) {
                homeHeader(width: contentWidth)

                komaboshiStage(
                    width: contentWidth,
                    height: stageHeight,
                    bottomRenderOverflow: tapHeight + verticalGap + 10
                )
                    .frame(maxWidth: .infinity)

                tapButton(height: tapHeight)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, topPadding)
            .padding(.bottom, 8)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
    }

    private var settingsScreen: some View {
        GeometryReader { proxy in
            let horizontalPadding: CGFloat = 24
            let contentWidth = proxy.size.width - horizontalPadding * 2
            let compact = proxy.size.height < 820
            let gap: CGFloat = compact ? 10 : 14
            let toolbarTop: CGFloat = compact ? 10 : 14

            VStack(alignment: .leading, spacing: 0) {
                settingsBackToolbar(paddingH: horizontalPadding, topInset: toolbarTop)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: gap) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("設定")
                                .font(.system(size: compact ? 32 : 36, weight: .light, design: .default))
                                .tracking(2)
                                .foregroundStyle(Theme.textPrimary)

                            Text(developerMode ? "開発者ログ・接続状況" : "ルーム設定・接続状況")
                                .font(.system(size: compact ? 16 : 17, weight: .regular))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .frame(width: contentWidth, alignment: .leading)

                        roomSettingsCard(compact: compact)
                        connectionStatusCard(compact: compact)
                        if developerMode {
                            developerLogCard(compact: compact)
                        } else {
                            batteryCard(compact: compact)
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                    .padding(.top, compact ? 14 : 20)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
    }

    private func settingsBackToolbar(paddingH: CGFloat, topInset: CGFloat) -> some View {
        HStack {
            Button {
                selectedScreen = .home
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                    Text("ホーム")
                        .font(.system(size: 17, weight: .medium))
                }
                .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(.horizontal, paddingH)
        .padding(.top, topInset)
        .padding(.bottom, 4)
    }

    private func homeHeader(width: CGFloat) -> some View {
        let iconSize: CGFloat = width < 360 ? 15 : 16

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text("Kobolin")
                    .font(.system(size: width < 360 ? 22 : 26, weight: .semibold, design: .default))
                    .tracking(width < 360 ? 0.4 : 0.85)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Spacer(minLength: 8)

                notificationBell(iconSize: width < 360 ? 19 : 22)
                homeSettingsGear(iconSize: width < 360 ? 19 : 22)
            }
            .zIndex(1)

            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 5) {
                    BluetoothShape()
                        .stroke(Theme.bleWire, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .frame(width: iconSize * 0.55, height: iconSize * 0.9)
                        .frame(width: max(18, iconSize + 6), alignment: .center)

                    Text(bluetoothDisplayText)
                        .foregroundStyle(Theme.bleWire)
                }

                Text("・")
                    .foregroundStyle(Theme.textTertiary)

                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: iconSize - 1, weight: .semibold))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(Theme.linkOk)
                        .frame(width: max(18, iconSize + 6), alignment: .center)

                    Text(internetDisplayText)
                        .foregroundStyle(Theme.linkOk)
                }
            }
            .font(.system(size: width < 360 ? 13 : 14, weight: .regular))
            .lineLimit(1)
            .minimumScaleFactor(0.66)
        }
        .frame(width: width, alignment: .leading)
    }

    private func homeSettingsGear(iconSize: CGFloat) -> some View {
        Image(systemName: "gearshape.fill")
            .font(.system(size: iconSize, weight: .medium))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(Theme.textSecondary)
            .frame(width: 44, height: 44)
            .scaleEffect(settingsLongPressProgress ? 0.94 : 1.0)
            .contentShape(Rectangle())
            .accessibilityLabel("設定")
            .onTapGesture {
                if suppressNextSettingsTap {
                    suppressNextSettingsTap = false
                    return
                }
                developerMode = false
                selectedScreen = .settings
            }
            .onLongPressGesture(
                minimumDuration: 3,
                maximumDistance: 44,
                pressing: { isPressing in
                    settingsLongPressProgress = isPressing
                },
                perform: {
                    suppressNextSettingsTap = true
                    settingsLongPressProgress = false
                    developerMode = true
                    selectedScreen = .settings
                }
            )
    }

    private func komaboshiStage(width: CGFloat, height: CGFloat, bottomRenderOverflow: CGFloat) -> some View {
        let dollHeight = min(height * 0.88, width * 1.02)
        let dollWidth = min(dollHeight / 1.36, width * 0.72)
        let horizontalBreathingRoom = min(48, width * 0.14)
        let verticalBreathingRoom = min(112, height * 0.28)
        let viewerWidth = min(width + horizontalBreathingRoom, dollWidth * 1.58)
        let viewerHeight = min(height + verticalBreathingRoom + bottomRenderOverflow, dollHeight * 1.92)
        let centerX = width / 2
        let dollCenterY = max(dollHeight / 2 + 4, height * 0.36)

        return ZStack {
            Komaboshi3DView(shakeToken: shakeToken)
                .frame(width: viewerWidth, height: viewerHeight)
                .allowsHitTesting(false)
                .position(x: centerX, y: dollCenterY)
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .onTapGesture {
            triggerShake()
        }
    }

    private func tapButton(height: CGFloat) -> some View {
        Button {
            triggerShake()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "hand.tap")
                    .font(.system(size: height * 0.36, weight: .medium))
                Text("タップで揺らす")
                    .font(.system(size: height * 0.32, weight: .semibold, design: .default))
            }
            .foregroundStyle(Color.white.opacity(0.96))
            .padding(.horizontal, 28)
            .frame(height: height)
            .background(
                LinearGradient(
                    colors: [Theme.accentLight, Theme.accent],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: Theme.accent.opacity(0.35), radius: 20, y: 10)
        }
        .buttonStyle(.plain)
    }

    private func notificationBell(iconSize: CGFloat) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                showNotificationBubble.toggle()
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "bell.fill")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 44, height: 44)
                
                if !viewModel.remoteShakeRecords.isEmpty {
                    Text("\(viewModel.remoteShakeRecords.count)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Color.red)
                        .clipShape(Capsule())
                        .offset(x: -4, y: 6)
                }
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if showNotificationBubble {
                notificationBubbleView
                    .offset(x: -10, y: 48)
            }
        }
    }

    private var notificationBubbleView: some View {
        VStack(alignment: .leading, spacing: 12) {
            let records = Array(viewModel.remoteShakeRecords.prefix(3))
            if records.isEmpty {
                Text("まだ通知はありません")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(records) { record in
                    Text("\(timeAgo(from: record.date))に相手が揺らしました")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                    
                    if record.id != records.last?.id {
                        Divider()
                    }
                }
            }
        }
        .padding(16)
        .background(
            Theme.surfaceStrong
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color.black.opacity(0.12), radius: 12, y: 6)
        )
        .overlay(alignment: .topTrailing) {
            Rectangle()
                .fill(Theme.surfaceStrong)
                .frame(width: 14, height: 14)
                .rotationEffect(.degrees(45))
                .offset(x: -24, y: -6)
        }
        .frame(width: 240, alignment: .trailing)
        .zIndex(100)
    }

    private func timeAgo(from date: Date) -> String {
        let diff = Int(Date().timeIntervalSince(date))
        if diff < 60 {
            return "たった今"
        } else if diff < 3600 {
            return "\(diff / 60)分前"
        } else {
            return "\(diff / 3600)時間前"
        }
    }

    private func roomSettingsCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 16) {
            Text("Room設定")
                .font(.system(size: compact ? 19 : 22, weight: .medium))
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 11) {
                TextField("room-demo", text: $viewModel.room)
                    .font(.system(size: compact ? 17 : 18, weight: .regular))
                    .foregroundStyle(Theme.textPrimary)
                    .tint(Theme.accent)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 13)
                    .frame(maxWidth: .infinity)
                    .frame(height: compact ? 48 : 54)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surfaceStrong))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    }
                    .onSubmit {
                        viewModel.applyRoom()
                    }

                Button {
                    viewModel.applyRoom()
                } label: {
                    Text("適用")
                        .font(.system(size: compact ? 17 : 18, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: compact ? 86 : 100, height: compact ? 48 : 54)
                        .background {
                            Capsule(style: .continuous).fill(Color.clear)
                        }
                        .overlay {
                            Capsule(style: .continuous)
                                .stroke(Theme.accent.opacity(0.55), lineWidth: 1.5)
                        }
                }
                .buttonStyle(.plain)
            }

            Picker("Role", selection: Binding(
                get: { viewModel.role },
                set: { viewModel.setRole($0) }
            )) {
                Text("A").tag("A")
                Text("B").tag("B")
            }
            .pickerStyle(.segmented)
            .tint(Theme.accent)
            .frame(height: compact ? 40 : 46)

            Button {
                viewModel.newRoom()
            } label: {
                Text("新規Room")
                    .font(.system(size: compact ? 16 : 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary.opacity(0.88))
                    .frame(height: compact ? 44 : 48)
                    .padding(.horizontal, 18)
                    .background(Capsule(style: .continuous).fill(Theme.surfaceStrong))
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
        }
        .padding(compact ? 18 : 20)
        .surfaceCard(cornerRadius: 22)
    }

    private func connectionStatusCard(compact: Bool) -> some View {
        HStack(spacing: 0) {
            ConnectionColumn(
                systemName: "bluetooth",
                iconColor: Theme.bleWire,
                title: "Bluetooth",
                value: bluetoothDisplayText,
                valueColor: Theme.linkOk,
                compact: compact
            )

            verticalDivider(height: compact ? 82 : 104)

            ConnectionColumn(
                systemName: "globe",
                iconColor: Theme.linkOk.opacity(0.92),
                title: "インターネット",
                value: internetDisplayText,
                valueColor: Theme.linkOk,
                compact: compact
            )

            verticalDivider(height: compact ? 82 : 104)

            ConnectionColumn(
                systemName: "stopwatch",
                iconColor: Theme.textSecondary,
                title: "遅延 (レイテンシ)",
                value: latencyDisplayText,
                valueColor: Theme.textPrimary,
                isLargeValue: true,
                compact: compact
            )
        }
        .padding(.vertical, compact ? 14 : 18)
        .surfaceCard(cornerRadius: 22)
    }

    private func batteryCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            Text("デバイスのバッテリー残量")
                .font(.system(size: compact ? 18 : 21, weight: .medium))
                .foregroundStyle(Theme.textPrimary)

            Text("接続デバイス：\(deviceDisplayName)")
                .font(.system(size: compact ? 15 : 17, weight: .regular))
                .foregroundStyle(Theme.textSecondary)

            HStack(alignment: .center) {
                Text("78%")
                    .font(.system(size: compact ? 30 : 34, weight: .light, design: .default))
                    .foregroundStyle(Theme.textPrimary)

                Spacer()

                BatteryIcon()
                    .frame(width: compact ? 54 : 62, height: compact ? 26 : 30)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Theme.surfaceStrong)
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Theme.linkOk,
                                    Theme.linkOk.opacity(0.82)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width * 0.78)
                }
            }
            .frame(height: compact ? 10 : 12)

            Text("接続中のIoTこまぼしデバイスのバッテリー残量を表示しています。")
                .font(.system(size: compact ? 13 : 15, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.84)
        }
        .padding(compact ? 18 : 20)
        .surfaceCard(cornerRadius: 22)
    }

    private func developerLogCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            Text("開発者ログ")
                .font(.system(size: compact ? 18 : 21, weight: .medium))
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 10) {
                logBadge("BLE", bluetoothDisplayText, color: Theme.bleWire)
                logBadge("MQTT", internetDisplayText, color: Theme.linkOk)
                logBadge("Delay", latencyDisplayText, color: Theme.textSecondary)
            }

            Text(viewModel.logText.isEmpty ? "ログはまだありません" : viewModel.logText)
                .font(.system(size: compact ? 10 : 11, weight: .regular, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(compact ? 8 : 10)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(compact ? 18 : 20)
        .surfaceCard(cornerRadius: 22)
    }

    private func logBadge(_ title: String, _ value: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(0.4)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(Capsule(style: .continuous).fill(Theme.surfaceStrong))
        .overlay(
            Capsule(style: .continuous)
                .stroke(Theme.hairlineSoft, lineWidth: 1)
        )
    }

    private var bluetoothDisplayText: String {
        let s = viewModel.ble.status
        if s.contains("接続済") || s.contains("書込OK") || s.contains("通知待ち") {
            return "接続済"
        }
        return s
    }

    private var internetDisplayText: String {
        let s = viewModel.mqttStatus
        if s == "接続済み" || s == "接続済" {
            return "接続済"
        }
        return s
    }

    private var latencyDisplayText: String {
        viewModel.latencyText.replacingOccurrences(of: "ms", with: " ms")
    }

    private var deviceDisplayName: String {
        viewModel.ble.connectedName == "-" ? "KobolinMotor" : viewModel.ble.connectedName
    }

    private func verticalDivider(height: CGFloat) -> some View {
        Rectangle()
            .fill(Theme.hairlineSoft)
            .frame(width: 1, height: height)
    }

    private func triggerShake() {
        viewModel.sendTapShake()

        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif

        shakeToken &+= 1
    }
}

private struct ConnectionColumn: View {
    let systemName: String
    let iconColor: Color
    let title: String
    let value: String
    let valueColor: Color
    var isLargeValue = false
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            if systemName == "bluetooth" {
                BluetoothShape()
                    .stroke(iconColor, style: StrokeStyle(lineWidth: compact ? 2.0 : 2.5, lineCap: .round, lineJoin: .round))
                    .frame(width: compact ? 14 : 17, height: compact ? 24 : 28)
                    .frame(height: compact ? 30 : 36)
            } else {
                Image(systemName: systemName)
                    .font(.system(size: compact ? 26 : 31, weight: .regular))
                    .foregroundStyle(iconColor)
                    .frame(height: compact ? 30 : 36)
            }

            Text(title)
                .font(.system(size: compact ? 12 : 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.72)
                .multilineTextAlignment(.center)

            Text(value)
                .font(.system(size: compact ? (isLargeValue ? 17 : 14) : (isLargeValue ? 21 : 16), weight: .semibold, design: .default))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct IconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 40, height: 40)
            .background(Circle().fill(Theme.surfaceStrong))
            .overlay(
                Circle()
                    .stroke(Theme.hairline, lineWidth: 1)
            )
    }
}

private struct BatteryIcon: View {
    private let edge = Color(red: 0.48, green: 0.82, blue: 0.68)
    private let fillTop = Color(red: 0.42, green: 0.78, blue: 0.64)
    private let fillBot = Color(red: 0.32, green: 0.62, blue: 0.52)

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            
            let shellW = w * 0.88
            let terminalW = w * 0.12
            let strokeW = max(1.5, h * 0.08)
            
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: h * 0.16, style: .continuous)
                    .strokeBorder(edge, lineWidth: strokeW)
                    .frame(width: shellW, height: h)

                RoundedRectangle(cornerRadius: h * 0.12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [fillTop, fillBot],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: (shellW - strokeW * 4) * 0.78, height: h - strokeW * 4)
                    .padding(.leading, strokeW * 2)

                RoundedRectangle(cornerRadius: h * 0.08, style: .continuous)
                    .strokeBorder(edge, lineWidth: strokeW)
                    .frame(width: terminalW, height: h * 0.45)
                    .offset(x: shellW - strokeW)
            }
        }
    }
}

private struct KomaboshiView: View {
    var body: some View {
        ZStack {
            dollBody
            decoration
            face
        }
        .shadow(color: Color.black.opacity(0.18), radius: 22, y: 14)
    }

    private var dollBody: some View {
        ZStack {
            EggShape()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.96, blue: 0.84),
                            Color(red: 0.98, green: 0.89, blue: 0.67),
                            Color(red: 0.90, green: 0.04, blue: 0.02),
                            Color(red: 0.74, green: 0.0, blue: 0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            EggShape()
                .fill(
                    RadialGradient(
                        colors: [
                            .white.opacity(0.58),
                            .white.opacity(0.05),
                            .clear
                        ],
                        center: .topLeading,
                        startRadius: 20,
                        endRadius: 260
                    )
                )
        }
    }

    private var decoration: some View {
        ZStack {
            Rectangle()
                .fill(Color(red: 0.75, green: 0.51, blue: 0.03))
                .frame(height: 18)
                .offset(y: 61)

            FanDecoration()
                .fill(Color(red: 0.77, green: 0.53, blue: 0.04))
                .frame(width: 126, height: 86)
                .offset(y: 135)

            FanDecoration()
                .fill(Color(red: 0.77, green: 0.53, blue: 0.04))
                .frame(width: 82, height: 54)
                .rotationEffect(.degrees(8))
                .offset(x: -118, y: 156)

            FanDecoration()
                .fill(Color(red: 0.77, green: 0.53, blue: 0.04))
                .frame(width: 82, height: 54)
                .rotationEffect(.degrees(-8))
                .offset(x: 118, y: 156)
        }
        .mask(EggShape())
    }

    private var face: some View {
        ZStack {
            Capsule()
                .fill(Color(red: 0.05, green: 0.05, blue: 0.05))
                .frame(width: 118, height: 28)
                .offset(y: -145)

            FaceArc()
                .stroke(.black, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .frame(width: 44, height: 24)
                .offset(x: -49, y: -80)

            FaceArc()
                .stroke(.black, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .frame(width: 44, height: 24)
                .offset(x: 49, y: -80)

            FaceArc()
                .stroke(.black, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .frame(width: 35, height: 18)
                .offset(x: -52, y: -118)

            FaceArc()
                .stroke(.black, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .frame(width: 35, height: 18)
                .offset(x: 52, y: -118)

            SmileShape()
                .stroke(Color(red: 0.88, green: 0.0, blue: 0.0), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .frame(width: 70, height: 35)
                .offset(y: -37)

            Ellipse()
                .fill(Color(red: 1.0, green: 0.61, blue: 0.57).opacity(0.9))
                .frame(width: 39, height: 26)
                .offset(x: -75, y: -50)

            Ellipse()
                .fill(Color(red: 1.0, green: 0.61, blue: 0.57).opacity(0.9))
                .frame(width: 39, height: 26)
                .offset(x: 75, y: -50)
        }
    }
}

private struct EggShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY * 0.78),
            control1: CGPoint(x: rect.maxX * 0.88, y: rect.minY + rect.height * 0.05),
            control2: CGPoint(x: rect.maxX, y: rect.midY)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control1: CGPoint(x: rect.maxX * 0.96, y: rect.maxY * 0.94),
            control2: CGPoint(x: rect.maxX * 0.72, y: rect.maxY)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY * 0.78),
            control1: CGPoint(x: rect.maxX * 0.28, y: rect.maxY),
            control2: CGPoint(x: rect.minX * 1.04, y: rect.maxY * 0.94)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control1: CGPoint(x: rect.minX, y: rect.midY),
            control2: CGPoint(x: rect.maxX * 0.12, y: rect.minY + rect.height * 0.05)
        )
        return path
    }
}

private struct FaceArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY))
        return path
    }
}

private struct SmileShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

private struct FanDecoration: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.maxY)
        let petalWidth = rect.width * 0.18
        let petalHeight = rect.height * 0.84

        for index in 0..<5 {
            let angle = CGFloat(index - 2) * .pi / 7
            let x = center.x + sin(angle) * rect.width * 0.36
            let y = center.y - cos(angle) * rect.height * 0.50
            let petal = CGRect(x: x - petalWidth / 2, y: y - petalHeight / 2, width: petalWidth, height: petalHeight)
            path.addEllipse(in: petal)
        }

        path.addRect(CGRect(x: rect.midX - 13, y: rect.maxY - 24, width: 26, height: 26))
        return path
    }
}

private extension View {
    func surfaceCard(cornerRadius: CGFloat) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.surface)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Theme.hairline.opacity(0.95),
                                Theme.hairline.opacity(0.35)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
    }
}

private struct BluetoothShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let cx = w / 2
        
        let topY = h * 0.05
        let bottomY = h * 0.95
        
        let q1Y = h * 0.275
        let q3Y = h * 0.725
        
        let iconW = h * 0.45
        let leftX = cx - iconW / 2
        let rightX = cx + iconW / 2
        
        path.move(to: CGPoint(x: leftX, y: q3Y))
        path.addLine(to: CGPoint(x: rightX, y: q1Y))
        path.addLine(to: CGPoint(x: cx, y: topY))
        path.addLine(to: CGPoint(x: cx, y: bottomY))
        path.addLine(to: CGPoint(x: rightX, y: q3Y))
        path.addLine(to: CGPoint(x: leftX, y: q1Y))
        
        return path
    }
}

#Preview {
    ContentView()
}
