import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ServiceManagement

// MARK: - Theme Palette

private enum ViperTheme {
    static let bg = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let cardBg = Color(red: 0.12, green: 0.135, blue: 0.165)
    static let cardBorder = Color.white.opacity(0.08)
    static let accent = Color(red: 0.10, green: 0.88, blue: 0.64)       // ViPER Emerald
    static let accentCyan = Color(red: 0.18, green: 0.78, blue: 0.98)
    static let warning = Color(red: 1.0, green: 0.72, blue: 0.22)
    static let danger = Color(red: 0.98, green: 0.34, blue: 0.38)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)
}

enum ViperTab: String, CaseIterable, Identifiable {
    case core = "核心音效"
    case spatial360 = "360°空间"
    case eq = "均衡器"
    case spatial = "卷积环绕"
    case routing = "增益路由"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .core: return "waveform.badge.plus"
        case .spatial360: return "dot.scope"
        case .eq: return "slider.vertical.3"
        case .spatial: return "dot.radiowaves.left.and.right"
        case .routing: return "speaker.wave.2.circle"
        }
    }
}

// MARK: - Main Control View

struct MainControlView: View {
    @ObservedObject var engine: AudioTapEngine
    var isFloatingWindow: Bool
    var onToggleFloating: () -> Void
    var onQuit: () -> Void

    @State private var selectedTab: ViperTab = .core
    @State private var showingSavePresetSheet = false
    @State private var newPresetName = ""
    @State private var launchAtLogin = (SMAppService.mainApp.status == .enabled)

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            meterStrip
            if engine.permissionHintVisible || engine.lastError != nil {
                permissionBanner
            }
            presetBar
            tabSelector

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    switch selectedTab {
                    case .core:
                        coreEffectsTab
                    case .spatial360:
                        spatial360Tab
                    case .eq:
                        equalizerTab
                    case .spatial:
                        spatialAndConvolverTab
                    case .routing:
                        masterAndRoutingTab
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
        }
        .frame(width: 446, height: 670)
        .background(ViperTheme.bg)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingSavePresetSheet) {
            savePresetSheet
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            // Logo badge
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: engine.isRunning && !engine.isBypassed
                                ? [ViperTheme.accent, ViperTheme.accentCyan]
                                : [Color.gray.opacity(0.4), Color.gray.opacity(0.25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 34, height: 34)
                Image(systemName: "waveform")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black.opacity(0.88))
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("KuiShe · 蝰蛇音效")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(ViperTheme.textPrimary)
                    if engine.isRunning {
                        Text(engine.isBypassed ? "原声对比中" : "已接管")
                            .font(.system(size: 9.5, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule().fill(
                                    engine.isBypassed
                                        ? ViperTheme.warning.opacity(0.25)
                                        : ViperTheme.accent.opacity(0.22)
                                )
                            )
                            .foregroundColor(engine.isBypassed ? ViperTheme.warning : ViperTheme.accent)
                    }
                }
                HStack(spacing: 4) {
                    Image(systemName: "headphones")
                        .font(.system(size: 10))
                    Text("\(engine.currentDeviceName) · \(Int(engine.currentSampleRate / 1000))kHz")
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .font(.system(size: 11))
                .foregroundColor(ViperTheme.textSecondary)
            }

            Spacer()

            // A/B Bypass Quick Compare
            Button {
                engine.isBypassed.toggle()
            } label: {
                Text(engine.isBypassed ? "恢复音效" : "原声 A/B")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(engine.isBypassed ? ViperTheme.warning : Color.white.opacity(0.10))
                    )
                    .foregroundColor(engine.isBypassed ? .black : .white)
            }
            .buttonStyle(.plain)
            .help("无爆音瞬间对比原声与蝰蛇音效")

            // Master Power Toggle
            Toggle("", isOn: $engine.config.masterEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(ViperTheme.accent)
                .controlSize(.small)
                .help("全局接管总开关")

            // Pin / Unpin floating window
            Button(action: onToggleFloating) {
                Image(systemName: isFloatingWindow ? "menubar.rectangle" : "macwindow.on.rectangle")
                    .font(.system(size: 13))
                    .foregroundColor(ViperTheme.textSecondary)
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .help(isFloatingWindow ? "切回菜单栏弹窗" : "弹出为独立悬浮窗口")
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Live Pro Audio Meters

    private var meterStrip: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text("OUT L")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(ViperTheme.textSecondary)
                    .frame(width: 34, alignment: .leading)
                LevelBar(level: engine.outputPeakL, accent: ViperTheme.accent)
                if engine.gainReductionDB < -0.2 {
                    Text(String(format: "GR %.1fdB", engine.gainReductionDB))
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(ViperTheme.warning)
                        .frame(width: 58, alignment: .trailing)
                } else {
                    Text(engine.isRunning ? "SAFE" : "IDLE")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(engine.isRunning ? ViperTheme.accent.opacity(0.8) : ViperTheme.textSecondary)
                        .frame(width: 58, alignment: .trailing)
                }
            }
            HStack(spacing: 8) {
                Text("OUT R")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(ViperTheme.textSecondary)
                    .frame(width: 34, alignment: .leading)
                LevelBar(level: engine.outputPeakR, accent: ViperTheme.accentCyan)
                Text(String(format: "%+.1fdB", engine.config.outputGainDB))
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(ViperTheme.textSecondary)
                    .frame(width: 58, alignment: .trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.28))
    }

    // MARK: - Permission / Error Banner

    private var permissionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(ViperTheme.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.lastError ?? "需要授予“仅系统音频录制”权限以接管系统声音")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }
            Spacer()
            Button("授权设置") {
                engine.openSystemAudioPrivacySettings()
            }
            .buttonStyle(.borderedProminent)
            .tint(ViperTheme.warning)
            .controlSize(.mini)

            Button("重试") {
                engine.startTap()
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(ViperTheme.warning.opacity(0.14))
    }

    // MARK: - Presets Bar

    private var presetBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ViperPreset.builtInPresets + engine.customPresets) { preset in
                    let isSelected = engine.activePresetID == preset.id
                    let isModified = preset.isBuiltIn && engine.hasUserEdits(for: preset.id)
                    Button {
                        engine.applyPreset(preset)
                    } label: {
                        HStack(spacing: 4) {
                            Text(preset.name)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                            if isModified {
                                Circle()
                                    .fill(isSelected ? Color.black.opacity(0.65) : ViperTheme.warning)
                                    .frame(width: 5, height: 5)
                            }
                            if !preset.isBuiltIn {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(isSelected ? .black.opacity(0.6) : .white.opacity(0.45))
                                    .onTapGesture {
                                        engine.deleteCustomPreset(id: preset.id)
                                    }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(
                                isSelected ? ViperTheme.accent : Color.white.opacity(0.08)
                            )
                        )
                        .foregroundColor(isSelected ? .black : .white.opacity(0.88))
                    }
                    .buttonStyle(.plain)
                    .help(isModified ? "\(preset.subtitle)（已自动保留您的自定义修改）" : preset.subtitle)
                }

                if let activeID = engine.activePresetID, engine.hasUserEdits(for: activeID) {
                    Button {
                        engine.resetCurrentPresetToFactory()
                    } label: {
                        Label("恢复默认", systemImage: "arrow.uturn.backward")
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Capsule().stroke(ViperTheme.warning.opacity(0.65), lineWidth: 1))
                            .foregroundColor(ViperTheme.warning)
                    }
                    .buttonStyle(.plain)
                    .help("仅将当前选中的模式恢复为出厂参数")
                }

                Button {
                    newPresetName = ""
                    showingSavePresetSheet = true
                } label: {
                    Label("存预设", systemImage: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().stroke(ViperTheme.accent.opacity(0.6), lineWidth: 1))
                        .foregroundColor(ViperTheme.accent)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Tabs

    private var tabSelector: some View {
        HStack(spacing: 4) {
            ForEach(ViperTab.allCases) { tab in
                let active = selectedTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(active ? Color.white.opacity(0.14) : Color.clear)
                    )
                    .foregroundColor(active ? ViperTheme.accent : ViperTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    // MARK: - TAB 1: Core ViPER FX (Fusion Scene Bar, Auto-Bass, Clarity, Dynamic, FET, Tube, Cure)

    private var coreEffectsTab: some View {
        VStack(spacing: 10) {
            // 0. Fusion Scene & Spatial Bar (Integrated directly inside 蝰蛇招牌!)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ViperTheme.accentCyan)
                    Text("声场与空间融合 · 一键叠加")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("不覆盖当前调音")
                        .font(.system(size: 9.5))
                        .foregroundColor(ViperTheme.textSecondary)
                }

                // Car Cabin / Live Concert 3-way fusion buttons
                HStack(spacing: 6) {
                    ForEach(AcousticSceneMode.allCases) { scene in
                        let selected = engine.config.acousticSceneMode == scene
                        Button {
                            engine.config.acousticSceneMode = scene
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: scene.icon)
                                    .font(.system(size: 11, weight: .semibold))
                                Text(scene.title)
                                    .font(.system(size: 11, weight: selected ? .bold : .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selected ? ViperTheme.accent : Color.white.opacity(0.08))
                            )
                            .foregroundColor(selected ? .black : .white.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                        .help(scene.subtitle)
                    }
                }

                if engine.config.acousticSceneMode != .off {
                    VStack(spacing: 6) {
                        Text(engine.config.acousticSceneMode.subtitle)
                            .font(.system(size: 10))
                            .foregroundColor(ViperTheme.accent.opacity(0.9))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        LabeledSlider(
                            title: "空间氛围浓度",
                            value: $engine.config.acousticSceneMix,
                            range: 0.1...1.0,
                            step: 0.02,
                            valueText: "\(Int(engine.config.acousticSceneMix * 100))%"
                        )
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                // Quick 360° Spatial Audio & 8D / Head-Tracking fusion row
                HStack(spacing: 8) {
                    Button {
                        engine.config.spatialEnabled.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "dot.scope")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text(engine.config.spatialEnabled ? "360° 空间音频 · 已开启" : "开启 360° 空间音频")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(engine.config.spatialEnabled ? ViperTheme.accentCyan : Color.white.opacity(0.08))
                        )
                        .foregroundColor(engine.config.spatialEnabled ? .black : .white.opacity(0.9))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedTab = .spatial360
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text(engine.config.spatialEnabled
                                 ? "\(directionName(engine.effectiveAzimuthDeg)) \(Int(engine.effectiveAzimuthDeg))°"
                                 : "调 360° 雷达")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(ViperTheme.accentCyan)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(ViperTheme.cardBg)
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(
                        (engine.config.acousticSceneMode != .off || engine.config.spatialEnabled)
                            ? ViperTheme.accentCyan.opacity(0.35)
                            : ViperTheme.cardBorder,
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            // 1. ViPER Bass (with Real-Time Adaptive Frequency & Gain Tracking!)
            ModuleCard(
                title: "蝰蛇低音 · ViPER Bass",
                subtitle: engine.config.viperBassAdaptive
                    ? "自适应追频：自动锁定每首歌低音主频并智能防破音"
                    : engine.config.viperBassMode.subtitle,
                icon: "speaker.wave.3.fill",
                isOn: $engine.config.viperBassEnabled
            ) {
                VStack(spacing: 10) {
                    Picker("模式", selection: $engine.config.viperBassMode) {
                        ForEach(ViperBassMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    // Adaptive Auto-Bass Switch + Live Telemetry Readout
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(engine.config.viperBassAdaptive ? ViperTheme.accent : ViperTheme.textSecondary)
                                Text("自适应低音追频与智能增益")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            if engine.config.viperBassAdaptive {
                                Text(String(format: "实时锁定：%d Hz · 智能增益 +%.1f dB",
                                            Int(engine.adaptiveBassFreqHz.rounded()),
                                            engine.adaptiveBassGainDB))
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(ViperTheme.accent)
                            } else {
                                Text("当前为手动固定频率模式")
                                    .font(.system(size: 10))
                                    .foregroundColor(ViperTheme.textSecondary)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: $engine.config.viperBassAdaptive)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .tint(ViperTheme.accent)
                            .controlSize(.small)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(Color.black.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    if !engine.config.viperBassAdaptive {
                        LabeledSlider(
                            title: "手动低音频率",
                            value: $engine.config.viperBassFreq,
                            range: 34...100,
                            step: 1,
                            valueText: "\(Int(engine.config.viperBassFreq)) Hz"
                        )
                    }

                    LabeledSlider(
                        title: engine.config.viperBassAdaptive ? "目标低音强度（随曲自动微调）" : "低音增益",
                        value: $engine.config.viperBassGainDB,
                        range: 0...18,
                        step: 0.5,
                        valueText: String(format: "+%.1f dB", engine.config.viperBassGainDB)
                    )
                }
            }

            // 2. ViPER Clarity
            ModuleCard(
                title: "蝰蛇清晰度 · ViPER Clarity",
                subtitle: engine.config.viperClarityMode.subtitle,
                icon: "sparkles",
                isOn: $engine.config.viperClarityEnabled
            ) {
                VStack(spacing: 10) {
                    Picker("清晰模式", selection: $engine.config.viperClarityMode) {
                        ForEach(ViperClarityMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    LabeledSlider(
                        title: "清晰度增益",
                        value: $engine.config.viperClarityGainDB,
                        range: 0...15,
                        step: 0.5,
                        valueText: String(format: "+%.1f dB", engine.config.viperClarityGainDB)
                    )
                }
            }

            // 3. Dynamic System
            ModuleCard(
                title: "动态系统 · Dynamic System",
                subtitle: "耳机频响匹配与动态低音瞬态增强",
                icon: "bolt.horizontal.circle.fill",
                isOn: $engine.config.dynamicSystemEnabled
            ) {
                VStack(spacing: 10) {
                    HStack {
                        Text("耳机类型")
                            .font(.system(size: 11.5))
                            .foregroundColor(ViperTheme.textSecondary)
                        Spacer()
                        Picker("", selection: $engine.config.dynamicDeviceType) {
                            ForEach(DynamicDeviceType.allCases) { dev in
                                Text(dev.title).tag(dev)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 175)
                    }

                    LabeledSlider(
                        title: "动态低音",
                        value: $engine.config.dynamicBass,
                        range: 0...1,
                        step: 0.01,
                        valueText: "\(Int(engine.config.dynamicBass * 100))%"
                    )
                }
            }

            // 4. FET Amp Compressor (V4A 推力放大引擎)
            ModuleCard(
                title: "FET 推力压缩 · FET Compressor",
                subtitle: "三分频能量密度倍增，解锁耳放级震撼推力（不压人声）",
                icon: "flame.circle.fill",
                isOn: $engine.config.fetEnabled
            ) {
                LabeledSlider(
                    title: "推力驱动强度",
                    value: $engine.config.fetDrive,
                    range: 0...1,
                    step: 0.02,
                    valueText: "\(Int(engine.config.fetDrive * 100))%"
                )
            }

            // 5. Tube Simulator (6N1J)
            ModuleCard(
                title: "电子管模拟 · Tube Simulator (6N1J)",
                subtitle: "偶次谐波胆机润色，消除数码生硬感",
                icon: "flame.fill",
                isOn: $engine.config.tubeEnabled
            ) {
                LabeledSlider(
                    title: "胆味温暖度",
                    value: $engine.config.tubeWarmth,
                    range: 0...1,
                    step: 0.02,
                    valueText: "\(Int(engine.config.tubeWarmth * 100))%"
                )
            }

            // 5. Cure Tech+ Auditory Protection
            ModuleCard(
                title: "听觉保护 · Cure Tech+",
                subtitle: "自然交叉馈送 + 刺耳频段柔化，久听不累",
                icon: "ear.badge.checkmark",
                isOn: $engine.config.cureEnabled
            ) {
                Picker("保护强度", selection: $engine.config.cureStrength) {
                    ForEach(CureStrength.allCases) { s in
                        Text(s.title).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    // MARK: - TAB 2: 360° Spatial Audio (Interactive Head Radar + 8D Orbit + AirPods Head Tracking)

    private var spatial360Tab: some View {
        VStack(spacing: 10) {
            ModuleCard(
                title: "360° 空间音频定位 · Binaural HRTF",
                subtitle: "拖动光球自由放置声源位置，支持全角度前后耳廓与头部遮蔽建模",
                icon: "dot.scope",
                isOn: $engine.config.spatialEnabled
            ) {
                VStack(spacing: 12) {
                    // Live direction summary pill
                    HStack {
                        Label(directionName(engine.effectiveAzimuthDeg), systemImage: "location.north.circle.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(ViperTheme.accent)
                        Spacer()
                        Text(String(format: "%+.0f° · 距离 %d%% · 张角 %.0f°",
                                    engine.effectiveAzimuthDeg,
                                    Int(engine.config.spatialDistance * 100),
                                    engine.config.spatialSpreadDeg))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(ViperTheme.textSecondary)
                    }

                    // Interactive 360° Head-Centered Radar Pad
                    SpatialRadarPad(
                        azimuthDeg: Binding(
                            get: { engine.config.spatialAzimuthDeg },
                            set: { newVal in
                                engine.config.spatialAzimuthDeg = newVal
                                if engine.config.spatialAutoOrbit {
                                    engine.orbitOffsetDeg = 0
                                }
                            }
                        ),
                        distance: $engine.config.spatialDistance,
                        displayAzimuthDeg: AudioTapEngine.wrapAngle180(
                            engine.config.spatialAzimuthDeg + (engine.config.spatialAutoOrbit ? engine.orbitOffsetDeg : 0)
                        ),
                        spreadDeg: engine.config.spatialSpreadDeg,
                        headYawDeg: engine.config.spatialHeadTracking ? engine.headYawDeg : 0
                    )
                    .frame(width: 224, height: 224)

                    // Quick 360° Compass Buttons
                    HStack(spacing: 6) {
                        quickAngleButton("正前方 0°", angle: 0)
                        quickAngleButton("右耳 90°", angle: 90)
                        quickAngleButton("脑后 180°", angle: 180)
                        quickAngleButton("左耳 -90°", angle: -90)
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    LabeledSlider(
                        title: "声源方位角",
                        value: $engine.config.spatialAzimuthDeg,
                        range: -180...180,
                        step: 1,
                        valueText: String(format: "%+.0f° (%@)",
                                          engine.config.spatialAzimuthDeg,
                                          directionName(engine.config.spatialAzimuthDeg))
                    )

                    LabeledSlider(
                        title: "声源距离（贴耳 ↔ 远场厅堂）",
                        value: $engine.config.spatialDistance,
                        range: 0...1,
                        step: 0.01,
                        valueText: "\(Int(engine.config.spatialDistance * 100))%"
                    )

                    LabeledSlider(
                        title: "立体声扬声器张角（单点 ↔ 全景）",
                        value: $engine.config.spatialSpreadDeg,
                        range: 0...120,
                        step: 2,
                        valueText: "\(Int(engine.config.spatialSpreadDeg))°"
                    )

                    LabeledSlider(
                        title: "空间外化反射（脱头感）",
                        value: $engine.config.spatialRoomAmount,
                        range: 0...1,
                        step: 0.02,
                        valueText: "\(Int(engine.config.spatialRoomAmount * 100))%"
                    )
                }
            }

            // 8D Auto-Orbit Module
            ModuleCard(
                title: "8D 自动环绕旋转 · Auto Orbit",
                subtitle: "让音乐围绕头部自动 360° 丝滑旋转",
                icon: "arrow.triangle.2.circlepath.circle.fill",
                isOn: Binding(
                    get: { engine.config.spatialEnabled && engine.config.spatialAutoOrbit },
                    set: { newVal in
                        if newVal { engine.config.spatialEnabled = true }
                        engine.config.spatialAutoOrbit = newVal
                    }
                )
            ) {
                VStack(spacing: 8) {
                    LabeledSlider(
                        title: "旋转速度与方向",
                        value: $engine.config.spatialOrbitSpeed,
                        range: -0.45...0.45,
                        step: 0.01,
                        valueText: orbitSpeedLabel(engine.config.spatialOrbitSpeed)
                    )
                    HStack(spacing: 6) {
                        Button("逆时针慢转") { engine.config.spatialOrbitSpeed = -0.10 }
                        Button("顺时针慢转") { engine.config.spatialOrbitSpeed = 0.10 }
                        Button("8D 律动快转") { engine.config.spatialOrbitSpeed = 0.24 }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }

            // AirPods Native Head Tracking
            ModuleCard(
                title: "AirPods 头部追踪 · Head Tracking",
                subtitle: "转动头部时声场固定在真实空间（支持 AirPods Pro / Max / 3代+）",
                icon: "airpodspro",
                isOn: Binding(
                    get: { engine.config.spatialEnabled && engine.config.spatialHeadTracking },
                    set: { newVal in
                        if newVal { engine.config.spatialEnabled = true }
                        engine.config.spatialHeadTracking = newVal
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(engine.headTrackingConnected ? ViperTheme.accent : ViperTheme.warning)
                            .frame(width: 7, height: 7)
                        Text(engine.headTrackingStatus)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(2)
                    }
                    HStack {
                        Text("提示：把声源放在 0° 正前方并校准后，向左/右转头即可感受声源固定在屏幕前。")
                            .font(.system(size: 10))
                            .foregroundColor(ViperTheme.textSecondary)
                        Spacer()
                        Button("校准正前") {
                            engine.recenterHeadTracking()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ViperTheme.accent.opacity(0.85))
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private func quickAngleButton(_ title: String, angle: Float) -> some View {
        let isNear = abs(AudioTapEngine.wrapAngle180(engine.config.spatialAzimuthDeg - angle)) < 8
        return Button(title) {
            engine.config.spatialAzimuthDeg = angle
            engine.orbitOffsetDeg = 0
        }
        .font(.system(size: 10.5, weight: isNear ? .bold : .medium))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(isNear ? ViperTheme.accent.opacity(0.25) : Color.white.opacity(0.08))
        .foregroundColor(isNear ? ViperTheme.accent : .white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .buttonStyle(.plain)
    }

    private func directionName(_ deg: Float) -> String {
        let a = AudioTapEngine.wrapAngle180(deg)
        switch a {
        case -22.5...22.5: return "正前方"
        case 22.5...67.5: return "右前方"
        case 67.5...112.5: return "正右耳"
        case 112.5...157.5: return "右后方"
        case -67.5..<(-22.5): return "左前方"
        case -112.5..<(-67.5): return "正左耳"
        case -157.5..<(-112.5): return "左后方"
        default: return "脑后方"
        }
    }

    private func orbitSpeedLabel(_ speed: Float) -> String {
        if abs(speed) < 0.01 { return "静止" }
        let dir = speed > 0 ? "顺时针" : "逆时针"
        let secPerRev = 1.0 / abs(speed)
        return String(format: "%@ · %.1f秒/圈", dir, secPerRev)
    }

    // MARK: - TAB 3: 10-Band FIREqualizer

    private var equalizerTab: some View {
        VStack(spacing: 10) {
            ModuleCard(
                title: "10 段均衡器 · FIREqualizer",
                subtitle: "31Hz – 16kHz 精密分频调音 (-12 ~ +12 dB)",
                icon: "slider.vertical.3",
                isOn: $engine.config.eqEnabled
            ) {
                VStack(spacing: 12) {
                    // Quick EQ curves
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(ViperPreset.eqQuickCurves, id: \.name) { curve in
                            Button(curve.name) {
                                engine.config.eqBands = curve.bands
                                engine.config.eqEnabled = true
                            }
                            .font(.system(size: 11, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(.white.opacity(0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .buttonStyle(.plain)
                        }
                    }

                    // Frequency Curve Preview
                    EQCurvePreview(bands: engine.config.eqBands)
                        .frame(height: 64)
                        .background(Color.black.opacity(0.32))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    // 10 Vertical Sliders
                    HStack(spacing: 4) {
                        ForEach(0..<10, id: \.self) { idx in
                            VerticalEQBandSlider(
                                label: ViperConfig.eqBandLabels[idx],
                                value: Binding(
                                    get: { idx < engine.config.eqBands.count ? engine.config.eqBands[idx] : 0 },
                                    set: { newVal in
                                        if engine.config.eqBands.count < 10 {
                                            engine.config.eqBands = Array(repeating: 0, count: 10)
                                        }
                                        engine.config.eqBands[idx] = newVal
                                    }
                                )
                            )
                        }
                    }
                    .frame(height: 190)

                    HStack {
                        Text("提示：双击任意频段可快速归零")
                            .font(.system(size: 10))
                            .foregroundColor(ViperTheme.textSecondary)
                        Spacer()
                        Button("全部归零") {
                            engine.config.eqBands = Array(repeating: 0, count: 10)
                        }
                        .font(.system(size: 11, weight: .medium))
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }
        }
    }

    // MARK: - TAB 3: Convolver (IRS) & Surround

    private var spatialAndConvolverTab: some View {
        VStack(spacing: 10) {
            // Convolver (IRS)
            ModuleCard(
                title: "脉冲反馈样本 · Convolver (IRS)",
                subtitle: "实时 FFT 卷积，兼容经典蝰蛇 .irs / .wav 文件",
                icon: "waveform.path.ecg.rectangle",
                isOn: $engine.config.convolverEnabled
            ) {
                VStack(spacing: 10) {
                    HStack {
                        Text("脉冲模型")
                            .font(.system(size: 11.5))
                            .foregroundColor(ViperTheme.textSecondary)
                        Spacer()
                        Picker("", selection: $engine.config.builtInIRS) {
                            ForEach(BuiltInIRS.allCases) { ir in
                                Text(ir.title).tag(ir)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 210)
                    }

                    HStack {
                        if !engine.config.customIRSName.isEmpty {
                            Text("已导入：\(engine.config.customIRSName)")
                                .font(.system(size: 10.5))
                                .foregroundColor(ViperTheme.accent)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text("支持导入 V4A 社区 .irs / .wav 样本")
                                .font(.system(size: 10.5))
                                .foregroundColor(ViperTheme.textSecondary)
                        }
                        Spacer()
                        Button {
                            chooseIRSFile()
                        } label: {
                            Label("导入 .irs / .wav", systemImage: "folder.badge.plus")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ViperTheme.accent.opacity(0.85))
                        .controlSize(.small)
                    }

                    LabeledSlider(
                        title: "卷积混合度",
                        value: $engine.config.convolverMix,
                        range: 0...1,
                        step: 0.02,
                        valueText: "\(Int(engine.config.convolverMix * 100))%"
                    )

                    LabeledSlider(
                        title: "交叉声道",
                        value: $engine.config.convolverCrossChannel,
                        range: 0...1,
                        step: 0.02,
                        valueText: "\(Int(engine.config.convolverCrossChannel * 100))%"
                    )
                }
            }

            // Field Surround
            ModuleCard(
                title: "场环绕 · Field Surround",
                subtitle: "M/S 声场拓宽（自动锁定低频居中，防止低音发散）",
                icon: "dot.radiowaves.left.and.right",
                isOn: $engine.config.fieldSurroundEnabled
            ) {
                VStack(spacing: 10) {
                    LabeledSlider(
                        title: "环绕强度",
                        value: $engine.config.fieldSurroundDepth,
                        range: 0...1,
                        step: 0.02,
                        valueText: "Lv \(max(1, Int(engine.config.fieldSurroundDepth * 10)))"
                    )
                    LabeledSlider(
                        title: "中置人声强度",
                        value: $engine.config.fieldSurroundMid,
                        range: 0...1,
                        step: 0.02,
                        valueText: "\(Int(engine.config.fieldSurroundMid * 100))%"
                    )
                }
            }

            // Differential Surround (Haas)
            ModuleCard(
                title: "差分环绕 · Differential Surround",
                subtitle: "哈斯效应微延迟立体声展宽",
                icon: "arrow.left.and.right.circle",
                isOn: $engine.config.diffSurroundEnabled
            ) {
                LabeledSlider(
                    title: "延迟时间",
                    value: $engine.config.diffSurroundDelayMs,
                    range: 1...20,
                    step: 0.5,
                    valueText: String(format: "%.1f ms", engine.config.diffSurroundDelayMs)
                )
            }

            // Headphone Surround+ (VHS+)
            ModuleCard(
                title: "耳机环绕引擎 · Headphone Surround+",
                subtitle: "模拟真实听音室早期反射声场",
                icon: "headphones.circle",
                isOn: $engine.config.vhsEnabled
            ) {
                Picker("环绕等级", selection: $engine.config.vhsLevel) {
                    ForEach(1...5, id: \.self) { lv in
                        Text("Lv \(lv)").tag(Int32(lv))
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    // MARK: - TAB 4: Master Gate, AGC & App Routing

    private var masterAndRoutingTab: some View {
        VStack(spacing: 10) {
            // Master Gate
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "dial.high.fill")
                        .foregroundColor(ViperTheme.accent)
                    Text("主输出控制 · Master Gate")
                        .font(.system(size: 12.5, weight: .bold))
                    Spacer()
                    Text("含前瞻砖墙防爆音")
                        .font(.system(size: 10))
                        .foregroundColor(ViperTheme.textSecondary)
                }

                LabeledSlider(
                    title: "输出增益",
                    value: $engine.config.outputGainDB,
                    range: -12...6,
                    step: 0.2,
                    valueText: String(format: "%+.1f dB", engine.config.outputGainDB)
                )

                LabeledSlider(
                    title: "左右声道平衡",
                    value: $engine.config.channelBalance,
                    range: -1...1,
                    step: 0.05,
                    valueText: balanceLabel(engine.config.channelBalance)
                )

                LabeledSlider(
                    title: "限幅阈值 (防削波)",
                    value: $engine.config.outputLimitDB,
                    range: -6...(-0.1),
                    step: 0.1,
                    valueText: String(format: "%.1f dB", engine.config.outputLimitDB)
                )
            }
            .padding(12)
            .background(ViperTheme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(ViperTheme.cardBorder, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            // Playback Gain Control (AGC)
            ModuleCard(
                title: "回放增益控制 · Playback Gain",
                subtitle: "自动平衡不同歌曲的响度差异",
                icon: "chart.bar.fill",
                isOn: $engine.config.agcEnabled
            ) {
                VStack(spacing: 10) {
                    Picker("效果强度", selection: $engine.config.agcStrength) {
                        ForEach(AGCStrength.allCases) { s in
                            Text(s.title).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    LabeledSlider(
                        title: "最大增益倍数",
                        value: $engine.config.agcMaxGain,
                        range: 1...8,
                        step: 0.5,
                        valueText: String(format: "%.1fx", engine.config.agcMaxGain)
                    )

                    LabeledSlider(
                        title: "输出阈值",
                        value: $engine.config.agcThresholdDB,
                        range: -6...0,
                        step: 0.5,
                        valueText: String(format: "%.1f dB", engine.config.agcThresholdDB)
                    )
                }
            }

            // System Audio Routing Mode
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .foregroundColor(ViperTheme.accentCyan)
                    Text("系统音频接管模式")
                        .font(.system(size: 12.5, weight: .bold))
                    Spacer()
                    Button {
                        engine.refreshAudioProcesses()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(ViperTheme.textSecondary)
                    .help("刷新音频应用列表")
                }

                Picker("", selection: $engine.config.routingMode) {
                    ForEach(AudioRoutingMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if engine.config.routingMode == .selectedApps {
                    if engine.audioProcesses.isEmpty {
                        Text("暂未检测到正在运行音频服务的 App，请先打开音乐软件后点击右上角刷新。")
                            .font(.system(size: 11))
                            .foregroundColor(ViperTheme.textSecondary)
                            .padding(.vertical, 6)
                    } else {
                        VStack(spacing: 4) {
                            ForEach(engine.audioProcesses) { proc in
                                let checked = engine.config.selectedBundleIDs.contains(proc.bundleID)
                                Button {
                                    engine.toggleSelectedApp(bundleID: proc.bundleID)
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(checked ? ViperTheme.accent : ViperTheme.textSecondary)
                                        Text(proc.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.white)
                                        Spacer()
                                        if proc.isRunningOutput {
                                            Text("播放中")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(ViperTheme.accent.opacity(0.2))
                                                .foregroundColor(ViperTheme.accent)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(checked ? 0.08 : 0.03))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                } else {
                    Text("自动接管全 Mac 所有音乐软件、浏览器和视频音频（自动排除本程序，退出即无缝恢复系统原声）。")
                        .font(.system(size: 11))
                        .foregroundColor(ViperTheme.textSecondary)
                }
            }
            .padding(12)
            .background(ViperTheme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(ViperTheme.cardBorder, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            // App System Preferences & Quit
            VStack(spacing: 8) {
                Toggle(isOn: Binding(
                    get: { launchAtLogin },
                    set: { newVal in
                        do {
                            if newVal {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                            launchAtLogin = (SMAppService.mainApp.status == .enabled)
                        } catch {
                            engine.lastError = "开机启动设置失败：\(error.localizedDescription)"
                        }
                    }
                )) {
                    Text("开机自动启动 KuiSheMusic")
                        .font(.system(size: 12))
                }
                .toggleStyle(.switch)
                .tint(ViperTheme.accent)
                .controlSize(.small)

                HStack {
                    Button("系统音频权限设置") {
                        engine.openSystemAudioPrivacySettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Button("退出 KuiSheMusic", action: onQuit)
                        .buttonStyle(.bordered)
                        .tint(ViperTheme.danger)
                        .controlSize(.small)
                }
            }
            .padding(12)
            .background(ViperTheme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(ViperTheme.cardBorder, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 11))
        }
    }

    // MARK: - Helpers

    private var savePresetSheet: some View {
        VStack(spacing: 14) {
            Text("保存当前蝰蛇调音为预设")
                .font(.system(size: 14, weight: .bold))
            TextField("例如：AirPods Pro 专属重低音", text: $newPresetName)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("取消") { showingSavePresetSheet = false }
                Spacer()
                Button("保存") {
                    engine.saveCustomPreset(name: newPresetName)
                    showingSavePresetSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(ViperTheme.accent)
                .disabled(newPresetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 300)
    }

    private func balanceLabel(_ v: Float) -> String {
        if abs(v) < 0.03 { return "居中" }
        return v < 0 ? String(format: "左 %d%%", Int(-v * 100)) : String(format: "右 %d%%", Int(v * 100))
    }

    private func chooseIRSFile() {
        let panel = NSOpenPanel()
        panel.title = "选择蝰蛇脉冲反馈样本 (.irs / .wav)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType(filenameExtension: "irs") ?? .data,
            .wav,
            .aiff,
            .audio
        ]
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            engine.importCustomIRS(url: url)
        }
    }
}

// MARK: - Reusable Pro-Audio UI Components

private struct ModuleCard<Content: View>: View {
    let title: String
    let subtitle: String
    let icon: String
    @Binding var isOn: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isOn ? ViperTheme.accent : ViperTheme.textSecondary)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(isOn ? .white : .white.opacity(0.65))
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(ViperTheme.textSecondary)
                }

                Spacer()

                Toggle("", isOn: $isOn)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .tint(ViperTheme.accent)
                    .controlSize(.small)
            }

            if isOn {
                Divider().overlay(Color.white.opacity(0.08))
                content()
            }
        }
        .padding(12)
        .background(ViperTheme.cardBg)
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(isOn ? ViperTheme.accent.opacity(0.28) : ViperTheme.cardBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let step: Float
    let valueText: String

    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5))
                    .foregroundColor(ViperTheme.textSecondary)
                Spacer()
                Text(valueText)
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(ViperTheme.accent)
            }
            Slider(value: $value, in: range, step: step)
                .tint(ViperTheme.accent)
                .controlSize(.small)
        }
    }
}

private struct LevelBar: View {
    let level: Float
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            let db = 20.0 * log10(max(Double(level), 1e-4)) // -80..0 dB
            let norm = CGFloat(max(0.0, min(1.0, (db + 54.0) / 54.0)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.09))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accent, ViperTheme.warning, ViperTheme.danger],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, geo.size.width * norm))
                    .animation(.linear(duration: 0.04), value: norm)
            }
        }
        .frame(height: 5)
    }
}

private struct VerticalEQBandSlider: View {
    let label: String
    @Binding var value: Float

    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%+.0f", value))
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundColor(abs(value) > 0.1 ? ViperTheme.accent : ViperTheme.textSecondary)

            GeometryReader { geo in
                let h = geo.size.height
                let norm = CGFloat((value + 12.0) / 24.0) // 0 at bottom, 1 at top
                let thumbY = h * (1.0 - norm)
                let midY = h * 0.5

                ZStack {
                    // Track
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 4)
                    // Center tick
                    Rectangle()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 12, height: 1)
                        .position(x: geo.size.width * 0.5, y: midY)
                    // Active fill from center
                    Capsule()
                        .fill(ViperTheme.accent)
                        .frame(width: 4, height: abs(thumbY - midY))
                        .position(x: geo.size.width * 0.5, y: (thumbY + midY) * 0.5)
                    // Thumb
                    Circle()
                        .fill(Color.white)
                        .shadow(color: ViperTheme.accent.opacity(0.6), radius: 3)
                        .frame(width: 12, height: 12)
                        .position(x: geo.size.width * 0.5, y: max(6, min(h - 6, thumbY)))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let clampedY = max(0, min(h, drag.location.y))
                            let n = Float(1.0 - (clampedY / h))
                            let db = (n * 24.0) - 12.0
                            value = (db * 2.0).rounded() / 2.0 // 0.5 dB steps
                        }
                )
                .onTapGesture(count: 2) {
                    value = 0.0
                }
            }

            Text(label)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(ViperTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct EQCurvePreview: View {
    let bands: [Float]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let pts: [CGPoint] = (0..<10).map { i in
                let val = i < bands.count ? bands[i] : 0
                let x = w * CGFloat(i) / 9.0
                let norm = CGFloat((val + 12.0) / 24.0)
                let y = h * (1.0 - norm)
                return CGPoint(x: x, y: y)
            }

            ZStack {
                // Zero dB line
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h * 0.5))
                    p.addLine(to: CGPoint(x: w, y: h * 0.5))
                }
                .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

                // Smooth fill under curve
                Path { p in
                    guard let first = pts.first else { return }
                    p.move(to: CGPoint(x: first.x, y: h * 0.5))
                    p.addLine(to: first)
                    for i in 1..<pts.count {
                        let prev = pts[i - 1]
                        let cur = pts[i]
                        let midX = (prev.x + cur.x) * 0.5
                        p.addCurve(to: cur, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: cur.y))
                    }
                    if let last = pts.last {
                        p.addLine(to: CGPoint(x: last.x, y: h * 0.5))
                    }
                    p.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [ViperTheme.accent.opacity(0.32), ViperTheme.accentCyan.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                // Curve stroke
                Path { p in
                    guard let first = pts.first else { return }
                    p.move(to: first)
                    for i in 1..<pts.count {
                        let prev = pts[i - 1]
                        let cur = pts[i]
                        let midX = (prev.x + cur.x) * 0.5
                        p.addCurve(to: cur, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: cur.y))
                    }
                }
                .stroke(
                    LinearGradient(colors: [ViperTheme.accent, ViperTheme.accentCyan], startPoint: .leading, endPoint: .trailing),
                    lineWidth: 2
                )
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }
}

// MARK: - Interactive 360° Spatial Audio Radar Pad

private struct SpatialRadarPad: View {
    @Binding var azimuthDeg: Float
    @Binding var distance: Float
    let displayAzimuthDeg: Float
    let spreadDeg: Float
    let headYawDeg: Float

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: size * 0.5, y: size * 0.5)
            let maxR = size * 0.43
            let minR = size * 0.16

            // Polar conversion: 0° = Top (Front), +90° = Right, ±180° = Bottom (Back), -90° = Left
            let currentR = minR + CGFloat(distance) * (maxR - minR)
            let rad = CGFloat(displayAzimuthDeg) * .pi / 180.0
            let orbPos = CGPoint(
                x: center.x + sin(rad) * currentR,
                y: center.y - cos(rad) * currentR
            )

            // Virtual Left & Right speakers along the same radius
            let halfSpreadRad = CGFloat(spreadDeg) * 0.5 * .pi / 180.0
            let spkL = CGPoint(
                x: center.x + sin(rad - halfSpreadRad) * currentR,
                y: center.y - cos(rad - halfSpreadRad) * currentR
            )
            let spkR = CGPoint(
                x: center.x + sin(rad + halfSpreadRad) * currentR,
                y: center.y - cos(rad + halfSpreadRad) * currentR
            )

            ZStack {
                // Dark radar background
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                ViperTheme.accent.opacity(0.14),
                                Color.black.opacity(0.45),
                                Color.black.opacity(0.65)
                            ],
                            center: .center,
                            startRadius: 4,
                            endRadius: maxR + 12
                        )
                    )

                // Distance rings
                ForEach([0.38, 0.69, 1.0], id: \.self) { frac in
                    Circle()
                        .stroke(Color.white.opacity(frac == 1.0 ? 0.18 : 0.09), lineWidth: 1)
                        .frame(width: maxR * 2 * frac, height: maxR * 2 * frac)
                }

                // Crosshair axes
                Path { p in
                    p.move(to: CGPoint(x: center.x, y: center.y - maxR))
                    p.addLine(to: CGPoint(x: center.x, y: center.y + maxR))
                    p.move(to: CGPoint(x: center.x - maxR, y: center.y))
                    p.addLine(to: CGPoint(x: center.x + maxR, y: center.y))
                }
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                // Compass Labels
                Text("前 0°")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(ViperTheme.accent.opacity(0.85))
                    .position(x: center.x, y: 8)
                Text("后 180°")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(ViperTheme.textSecondary)
                    .position(x: center.x, y: size - 8)
                Text("左")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(ViperTheme.textSecondary)
                    .position(x: 9, y: center.y)
                Text("右")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(ViperTheme.textSecondary)
                    .position(x: size - 9, y: center.y)

                // Acoustic beam cone from head to Virtual L/R speakers
                if spreadDeg > 4 {
                    Path { p in
                        p.move(to: center)
                        p.addLine(to: spkL)
                        p.addArc(
                            center: center,
                            radius: currentR,
                            startAngle: .degrees(Double(displayAzimuthDeg - spreadDeg * 0.5) - 90),
                            endAngle: .degrees(Double(displayAzimuthDeg + spreadDeg * 0.5) - 90),
                            clockwise: false
                        )
                        p.closeSubpath()
                    }
                    .fill(
                        RadialGradient(
                            colors: [ViperTheme.accent.opacity(0.28), ViperTheme.accentCyan.opacity(0.06)],
                            center: .center,
                            startRadius: 8,
                            endRadius: currentR
                        )
                    )

                    // Virtual L & R speaker dots
                    Circle()
                        .fill(ViperTheme.accentCyan)
                        .frame(width: 7, height: 7)
                        .position(spkL)
                    Circle()
                        .fill(ViperTheme.accentCyan)
                        .frame(width: 7, height: 7)
                        .position(spkR)
                }

                // Line from head center to main sound orb
                Path { p in
                    p.move(to: center)
                    p.addLine(to: orbPos)
                }
                .stroke(ViperTheme.accent.opacity(0.45), lineWidth: 1.5)

                // Center Listener Head Icon (rotates live with AirPods Head Tracking!)
                ZStack {
                    // Left & right headphone earcups
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 5, height: 14)
                        .offset(x: -14)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 5, height: 14)
                        .offset(x: 14)
                    // Nose/facing pointer (points UP = 0° Front)
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: -17))
                        p.addLine(to: CGPoint(x: -4, y: -11))
                        p.addLine(to: CGPoint(x: 4, y: -11))
                        p.closeSubpath()
                    }
                    .fill(ViperTheme.accent)
                    .offset(x: 16, y: 16)
                    // Head circle
                    Circle()
                        .fill(Color(red: 0.16, green: 0.18, blue: 0.22))
                        .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1.5))
                        .frame(width: 24, height: 24)
                }
                .frame(width: 32, height: 32)
                .rotationEffect(.degrees(Double(headYawDeg)))
                .position(center)

                // Draggable Glowing Sound Source Orb
                ZStack {
                    Circle()
                        .fill(ViperTheme.accent.opacity(0.30))
                        .frame(width: 30, height: 30)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [ViperTheme.accent, ViperTheme.accentCyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 18, height: 18)
                        .shadow(color: ViperTheme.accent.opacity(0.85), radius: 6)
                    Image(systemName: "music.note")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.black)
                }
                .position(orbPos)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let dx = drag.location.x - center.x
                        let dy = drag.location.y - center.y
                        let r = hypot(dx, dy)
                        // Angle: 0° = top (dx=0, dy<0), +90° = right (dx>0, dy=0)
                        let angleRad = atan2(dx, -dy)
                        let deg = Float(angleRad * 180.0 / .pi)
                        azimuthDeg = deg.rounded()
                        let normDist = Float((r - minR) / (maxR - minR))
                        distance = max(0.0, min(1.0, normDist))
                    }
            )
        }
    }
}
