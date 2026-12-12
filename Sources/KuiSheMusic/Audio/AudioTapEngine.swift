import Foundation
import CoreAudio
import AudioToolbox
import AppKit
import Combine
import CoreMotion
import ViperDSP

// MARK: - Real-Time Lock-Free Render Context (C-callback safe, zero allocations)

final class RenderContext {
    let dsp: OpaquePointer // ViperDSPEngine*
    let maxFrames: Int = 8192
    let inL: UnsafeMutablePointer<Float>
    let inR: UnsafeMutablePointer<Float>
    let outL: UnsafeMutablePointer<Float>
    let outR: UnsafeMutablePointer<Float>
    var tapInputBufferOffset: Int = 0

    init(sampleRate: Double) {
        self.dsp = viper_dsp_create(sampleRate)
        self.inL = UnsafeMutablePointer<Float>.allocate(capacity: maxFrames)
        self.inR = UnsafeMutablePointer<Float>.allocate(capacity: maxFrames)
        self.outL = UnsafeMutablePointer<Float>.allocate(capacity: maxFrames)
        self.outR = UnsafeMutablePointer<Float>.allocate(capacity: maxFrames)
        self.inL.initialize(repeating: 0, count: maxFrames)
        self.inR.initialize(repeating: 0, count: maxFrames)
        self.outL.initialize(repeating: 0, count: maxFrames)
        self.outR.initialize(repeating: 0, count: maxFrames)
    }

    deinit {
        viper_dsp_destroy(dsp)
        inL.deallocate()
        inR.deallocate()
        outL.deallocate()
        outR.deallocate()
    }
}

// Pure C-convention Core Audio IOProc: zero Swift ARC, zero locks, zero heap allocations.
private func kuisheAudioIOProc(
    inDevice: AudioObjectID,
    inNow: UnsafePointer<AudioTimeStamp>,
    inInputData: UnsafePointer<AudioBufferList>,
    inInputTime: UnsafePointer<AudioTimeStamp>,
    outOutputData: UnsafeMutablePointer<AudioBufferList>,
    inOutputTime: UnsafePointer<AudioTimeStamp>,
    inClientData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let clientData = inClientData else { return noErr }
    let ctx = Unmanaged<RenderContext>.fromOpaque(clientData).takeUnretainedValue()

    let outList = UnsafeMutableAudioBufferListPointer(outOutputData)
    let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))

    // Determine frame count from first non-nil output buffer
    var frameCount = 0
    for buf in outList {
        if buf.mData != nil && buf.mNumberChannels > 0 && buf.mDataByteSize > 0 {
            frameCount = Int(buf.mDataByteSize) / (MemoryLayout<Float>.size * Int(buf.mNumberChannels))
            break
        }
    }
    if frameCount <= 0 { return noErr }
    let frames = min(frameCount, ctx.maxFrames)

    // Zero input scratch first
    memset(ctx.inL, 0, frames * MemoryLayout<Float>.size)
    memset(ctx.inR, 0, frames * MemoryLayout<Float>.size)

    // Locate the Tap's input buffer(s) starting at tapInputBufferOffset
    let startIdx = (ctx.tapInputBufferOffset < inList.count) ? ctx.tapInputBufferOffset : 0

    var firstTapBufIdx = -1
    var secondTapBufIdx = -1
    var idx = startIdx
    while idx < inList.count {
        let b = inList[idx]
        if b.mData != nil && b.mDataByteSize > 0 && b.mNumberChannels > 0 {
            if firstTapBufIdx == -1 {
                firstTapBufIdx = idx
            } else if secondTapBufIdx == -1 {
                secondTapBufIdx = idx
                break
            }
        }
        idx += 1
    }
    // Fallback if offset missed active tap buffer
    if firstTapBufIdx == -1 && startIdx > 0 {
        var j = 0
        while j < inList.count {
            let b = inList[j]
            if b.mData != nil && b.mDataByteSize > 0 && b.mNumberChannels > 0 {
                if firstTapBufIdx == -1 {
                    firstTapBufIdx = j
                } else if secondTapBufIdx == -1 {
                    secondTapBufIdx = j
                    break
                }
            }
            j += 1
        }
    }

    // Extract input audio into planar Float32 (inL, inR)
    if firstTapBufIdx >= 0 {
        let b0 = inList[firstTapBufIdx]
        let ch0 = Int(b0.mNumberChannels)
        if let raw0 = b0.mData {
            let src0 = raw0.assumingMemoryBound(to: Float.self)
            let availableFrames = Int(b0.mDataByteSize) / (MemoryLayout<Float>.size * ch0)
            let n = min(frames, availableFrames)

            if ch0 >= 2 {
                // Interleaved stereo (or multi-channel)
                var i = 0
                while i < n {
                    let base = i * ch0
                    ctx.inL[i] = src0[base]
                    ctx.inR[i] = src0[base + 1]
                    i += 1
                }
            } else if secondTapBufIdx >= 0, let raw1 = inList[secondTapBufIdx].mData {
                // Non-interleaved stereo (2 mono buffers)
                let src1 = raw1.assumingMemoryBound(to: Float.self)
                let avail1 = Int(inList[secondTapBufIdx].mDataByteSize) / MemoryLayout<Float>.size
                let n2 = min(n, avail1)
                memcpy(ctx.inL, src0, n2 * MemoryLayout<Float>.size)
                memcpy(ctx.inR, src1, n2 * MemoryLayout<Float>.size)
            } else {
                // Mono source -> duplicate to L and R
                memcpy(ctx.inL, src0, n * MemoryLayout<Float>.size)
                memcpy(ctx.inR, src0, n * MemoryLayout<Float>.size)
            }
        }
    }

    // Run C++ Real-Time ViPER DSP Pipeline
    viper_dsp_process_planar(ctx.dsp, ctx.inL, ctx.inR, ctx.outL, ctx.outR, Int32(frames))

    // Write planar output (outL, outR) to hardware output buffers
    var validOutBufCount = 0
    for buf in outList {
        if buf.mData != nil && buf.mDataByteSize > 0 && buf.mNumberChannels > 0 {
            validOutBufCount += 1
        }
    }

    var monoBufSeen = 0
    for buf in outList {
        guard let raw = buf.mData, buf.mDataByteSize > 0, buf.mNumberChannels > 0 else { continue }
        let ch = Int(buf.mNumberChannels)
        let dst = raw.assumingMemoryBound(to: Float.self)
        let capFrames = Int(buf.mDataByteSize) / (MemoryLayout<Float>.size * ch)
        let n = min(frames, capFrames)

        if ch >= 2 {
            // Interleaved output
            var i = 0
            while i < n {
                let base = i * ch
                dst[base] = ctx.outL[i]
                dst[base + 1] = ctx.outR[i]
                var extra = 2
                while extra < ch {
                    dst[base + extra] = 0.0
                    extra += 1
                }
                i += 1
            }
        } else {
            // Non-interleaved output
            if validOutBufCount == 1 {
                // Single mono speaker
                var i = 0
                while i < n {
                    dst[i] = 0.5 * (ctx.outL[i] + ctx.outR[i])
                    i += 1
                }
            } else if monoBufSeen == 0 {
                memcpy(dst, ctx.outL, n * MemoryLayout<Float>.size)
            } else if monoBufSeen == 1 {
                memcpy(dst, ctx.outR, n * MemoryLayout<Float>.size)
            } else {
                memset(dst, 0, n * MemoryLayout<Float>.size)
            }
            monoBufSeen += 1
        }
    }

    return noErr
}

// MARK: - Main Audio Tap & ViPER Controller

@MainActor
final class AudioTapEngine: ObservableObject {
    static let shared = AudioTapEngine()

    // Published State for SwiftUI
    @Published var config: ViperConfig = ViperConfig() {
        didSet {
            guard !isRestoring else { return }
            if !isApplyingPreset, let activeID = activePresetID {
                savePresetOverride(id: activeID, config: config)
            }
            saveConfig()
            syncDSPParams()
            if oldValue.masterEnabled != config.masterEnabled {
                if config.masterEnabled {
                    startTap()
                } else {
                    stopTap()
                }
            } else if oldValue.routingMode != config.routingMode
                        || oldValue.selectedBundleIDs != config.selectedBundleIDs {
                if config.masterEnabled {
                    restartTap()
                }
            }
            if oldValue.builtInIRS != config.builtInIRS
                || oldValue.customIRSPath != config.customIRSPath {
                reloadIRS()
            }
            if oldValue.spatialEnabled != config.spatialEnabled
                || oldValue.spatialHeadTracking != config.spatialHeadTracking {
                updateHeadTrackingState()
            }
            if oldValue.spatialAutoOrbit != config.spatialAutoOrbit && !config.spatialAutoOrbit {
                orbitOffsetDeg = 0
                syncDSPParams()
            }
        }
    }

    @Published var isBypassed: Bool = false {
        didSet {
            syncDSPParams()
        }
    }

    @Published var isRunning: Bool = false
    @Published var currentDeviceName: String = "检测中..."
    @Published var currentSampleRate: Double = 48000.0
    @Published var statusText: String = "准备就绪"
    @Published var lastError: String? = nil
    @Published var permissionHintVisible: Bool = false

    // Real-time meters (0.0 .. 1.0 linear + GR dB + Adaptive Bass Telemetry)
    @Published var inputPeakL: Float = 0
    @Published var inputPeakR: Float = 0
    @Published var outputPeakL: Float = 0
    @Published var outputPeakR: Float = 0
    @Published var gainReductionDB: Float = 0
    @Published var adaptiveBassFreqHz: Float = 56.0
    @Published var adaptiveBassGainDB: Float = 10.5

    // Presets & Processes
    @Published var activePresetID: String? = "viper_signature"
    @Published var customPresets: [ViperPreset] = []
    @Published var presetOverrides: [String: ViperConfig] = [:]
    @Published var audioProcesses: [AudioProcessInfo] = []

    // 360° Spatial Audio Runtime State (zero disk writes at 30-60fps)
    @Published var headYawDeg: Float = 0.0
    @Published var orbitOffsetDeg: Float = 0.0
    @Published var headTrackingConnected: Bool = false
    @Published var headTrackingStatus: String = "未开启头部追踪"

    var effectiveAzimuthDeg: Float {
        let base = config.spatialAzimuthDeg + (config.spatialAutoOrbit ? orbitOffsetDeg : 0)
        let tracked = config.spatialHeadTracking ? (base - headYawDeg) : base
        return Self.wrapAngle180(tracked)
    }

    // Core Audio Objects
    private let renderCtx: RenderContext
    private let motionManager = CMHeadphoneMotionManager()
    private var headRefYawDeg: Float? = nil
    private var lastRawYawDeg: Float = 0.0
    private var tapID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID: AudioDeviceID = AudioDeviceID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID? = nil
    private var observedDeviceID: AudioDeviceID = AudioDeviceID(kAudioObjectUnknown)

    private var defaultDeviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var sampleRateListenerBlock: AudioObjectPropertyListenerBlock?
    private var meterTimer: Timer?
    private var deviceChangeWorkItem: DispatchWorkItem?
    private var isRestoring = false
    private var isApplyingPreset = false

    private let configDefaultsKey = "com.kuishe.KuiSheMusic.config.v6"
    private let customPresetsDefaultsKey = "com.kuishe.KuiSheMusic.customPresets.v1"
    private let presetOverridesDefaultsKey = "com.kuishe.KuiSheMusic.presetOverrides.v6"
    private let activePresetDefaultsKey = "com.kuishe.KuiSheMusic.activePreset.v6"

    private init() {
        let initialDevice = CoreAudioHelpers.defaultOutputDeviceID()
        let initialSR = initialDevice != kAudioObjectUnknown
            ? CoreAudioHelpers.nominalSampleRate(for: initialDevice)
            : 48000.0
        self.renderCtx = RenderContext(sampleRate: initialSR)
        self.currentSampleRate = initialSR
        if initialDevice != kAudioObjectUnknown {
            self.currentDeviceName = CoreAudioHelpers.deviceName(for: initialDevice)
        }

        loadPersistedState()
        syncDSPParams()
        reloadIRS()
        installDefaultOutputListener()
        refreshAudioProcesses()
        startMeterTimer()
        updateHeadTrackingState()

        if config.masterEnabled {
            startTap()
        }
    }

    deinit {
        meterTimer?.invalidate()
        motionManager.stopDeviceMotionUpdates()
    }

    static func wrapAngle180(_ deg: Float) -> Float {
        var a = deg.truncatingRemainder(dividingBy: 360.0)
        if a > 180.0 { a -= 360.0 }
        if a < -180.0 { a += 360.0 }
        return a
    }

    // MARK: - AirPods Head Tracking (CoreMotion)

    func recenterHeadTracking() {
        headRefYawDeg = lastRawYawDeg
        headYawDeg = 0.0
        syncDSPParams()
    }

    func updateHeadTrackingState() {
        guard config.spatialEnabled && config.spatialHeadTracking else {
            if motionManager.isDeviceMotionActive {
                motionManager.stopDeviceMotionUpdates()
            }
            headTrackingConnected = false
            headYawDeg = 0.0
            headRefYawDeg = nil
            headTrackingStatus = "未开启头部追踪"
            syncDSPParams()
            return
        }

        guard motionManager.isDeviceMotionAvailable else {
            headTrackingConnected = false
            headTrackingStatus = "当前耳机不支持头部追踪（需 AirPods Pro / Max / 3代+）"
            return
        }

        headRefYawDeg = nil
        headTrackingStatus = "正在连接 AirPods 传感器（戴上耳机轻微转头即可触发）..."
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            Task { @MainActor in
                guard let self else { return }
                if let err = error {
                    self.headTrackingConnected = false
                    self.headTrackingStatus = "头部追踪授权或连接失败：\(err.localizedDescription)"
                    return
                }
                guard let m = motion else { return }
                // CoreMotion attitude.yaw: radians, turning head LEFT is positive; negate so RIGHT = +deg
                let rawDeg = Float(-m.attitude.yaw * 180.0 / .pi)
                self.lastRawYawDeg = rawDeg
                if self.headRefYawDeg == nil {
                    self.headRefYawDeg = rawDeg
                }
                let delta = Self.wrapAngle180(rawDeg - (self.headRefYawDeg ?? 0))
                self.headYawDeg = delta
                self.headTrackingConnected = true
                self.headTrackingStatus = String(format: "已连接 AirPods 头部追踪 · 转头 %+.0f°", delta)
                self.syncDSPParams()
            }
        }
    }

    // MARK: - Persistence & Presets

    private func loadPersistedState() {
        isRestoring = true
        defer { isRestoring = false }

        if let data = UserDefaults.standard.data(forKey: configDefaultsKey),
           let decoded = try? JSONDecoder().decode(ViperConfig.self, from: data) {
            self.config = decoded
        }
        if let data = UserDefaults.standard.data(forKey: customPresetsDefaultsKey),
           let decoded = try? JSONDecoder().decode([ViperPreset].self, from: data) {
            self.customPresets = decoded
        }
        if let data = UserDefaults.standard.data(forKey: presetOverridesDefaultsKey),
           let decoded = try? JSONDecoder().decode([String: ViperConfig].self, from: data) {
            self.presetOverrides = decoded
        }
        self.activePresetID = UserDefaults.standard.string(forKey: activePresetDefaultsKey) ?? "viper_signature"
    }

    private func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: configDefaultsKey)
        }
    }

    private func savePresetOverride(id: String, config cfg: ViperConfig) {
        presetOverrides[id] = cfg
        if let idx = customPresets.firstIndex(where: { $0.id == id }) {
            customPresets[idx].config = cfg
            persistCustomPresets()
        }
        persistPresetOverrides()
    }

    private func persistPresetOverrides() {
        if let data = try? JSONEncoder().encode(presetOverrides) {
            UserDefaults.standard.set(data, forKey: presetOverridesDefaultsKey)
        }
    }

    func hasUserEdits(for presetID: String) -> Bool {
        guard let builtIn = ViperPreset.builtInPresets.first(where: { $0.id == presetID }),
              let saved = presetOverrides[presetID] else {
            return false
        }
        var a = saved
        var b = builtIn.config
        a.masterEnabled = true; b.masterEnabled = true
        a.routingMode = .globalAll; b.routingMode = .globalAll
        a.selectedBundleIDs = []; b.selectedBundleIDs = []
        return a != b
    }

    func applyPreset(_ preset: ViperPreset) {
        // 1. Preserve any edits on the preset we are leaving
        if let currentID = activePresetID {
            savePresetOverride(id: currentID, config: config)
        }

        // 2. Restore user's previously saved config for this preset (if any), else factory default
        var targetConfig = presetOverrides[preset.id] ?? preset.config
        targetConfig.masterEnabled = config.masterEnabled
        targetConfig.routingMode = config.routingMode
        targetConfig.selectedBundleIDs = config.selectedBundleIDs

        isApplyingPreset = true
        self.activePresetID = preset.id
        UserDefaults.standard.set(preset.id, forKey: activePresetDefaultsKey)
        self.config = targetConfig
        isApplyingPreset = false
        self.isBypassed = false
    }

    func resetCurrentPresetToFactory() {
        guard let id = activePresetID,
              let builtIn = ViperPreset.builtInPresets.first(where: { $0.id == id }) else { return }
        presetOverrides.removeValue(forKey: id)
        persistPresetOverrides()

        var factoryConfig = builtIn.config
        factoryConfig.masterEnabled = config.masterEnabled
        factoryConfig.routingMode = config.routingMode
        factoryConfig.selectedBundleIDs = config.selectedBundleIDs

        isApplyingPreset = true
        self.config = factoryConfig
        isApplyingPreset = false
    }

    func saveCustomPreset(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let preset = ViperPreset(
            id: "custom_\(UUID().uuidString)",
            name: trimmed,
            subtitle: "用户自定义调音",
            isBuiltIn: false,
            config: config
        )
        customPresets.append(preset)
        presetOverrides[preset.id] = config
        activePresetID = preset.id
        persistCustomPresets()
        persistPresetOverrides()
    }

    func deleteCustomPreset(id: String) {
        customPresets.removeAll { $0.id == id }
        presetOverrides.removeValue(forKey: id)
        if activePresetID == id { activePresetID = nil }
        persistCustomPresets()
        persistPresetOverrides()
    }

    private func persistCustomPresets() {
        if let data = try? JSONEncoder().encode(customPresets) {
            UserDefaults.standard.set(data, forKey: customPresetsDefaultsKey)
        }
        UserDefaults.standard.set(activePresetID, forKey: activePresetDefaultsKey)
    }

    // MARK: - DSP Sync & IRS Loading

    private func syncDSPParams() {
        var cParams = config.toCParams(bypass: isBypassed, effectiveAzimuthDeg: effectiveAzimuthDeg)
        viper_dsp_set_params(renderCtx.dsp, &cParams)
    }

    func importCustomIRS(url: URL) {
        let sr = currentSampleRate
        let dspPtr = renderCtx.dsp
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let (left, right) = try IRSLoader.loadExternalFile(url: url, targetSampleRate: sr)
                left.withUnsafeBufferPointer { lPtr in
                    right.withUnsafeBufferPointer { rPtr in
                        viper_dsp_set_impulse_response(
                            dspPtr,
                            lPtr.baseAddress,
                            rPtr.baseAddress,
                            Int32(min(left.count, right.count))
                        )
                    }
                }
                Task { @MainActor in
                    self?.config.customIRSPath = url.path
                    self?.config.customIRSName = url.lastPathComponent
                    self?.config.builtInIRS = .customFile
                    self?.config.convolverEnabled = true
                    self?.lastError = nil
                }
            } catch {
                Task { @MainActor in
                    self?.lastError = "IRS 加载失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func reloadIRS() {
        let irsType = config.builtInIRS
        let customPath = config.customIRSPath
        let sr = currentSampleRate
        let dspPtr = renderCtx.dsp

        DispatchQueue.global(qos: .userInitiated).async {
            if irsType == .none {
                viper_dsp_clear_impulse_response(dspPtr)
                return
            }
            if irsType == .customFile {
                guard !customPath.isEmpty else {
                    viper_dsp_clear_impulse_response(dspPtr)
                    return
                }
                let url = URL(fileURLWithPath: customPath)
                if let (left, right) = try? IRSLoader.loadExternalFile(url: url, targetSampleRate: sr) {
                    left.withUnsafeBufferPointer { lPtr in
                        right.withUnsafeBufferPointer { rPtr in
                            viper_dsp_set_impulse_response(
                                dspPtr,
                                lPtr.baseAddress,
                                rPtr.baseAddress,
                                Int32(min(left.count, right.count))
                            )
                        }
                    }
                } else {
                    viper_dsp_clear_impulse_response(dspPtr)
                }
                return
            }

            if let (left, right) = IRSLoader.synthesizeBuiltIn(irsType, sampleRate: sr) {
                left.withUnsafeBufferPointer { lPtr in
                    right.withUnsafeBufferPointer { rPtr in
                        viper_dsp_set_impulse_response(
                            dspPtr,
                            lPtr.baseAddress,
                            rPtr.baseAddress,
                            Int32(min(left.count, right.count))
                        )
                    }
                }
            }
        }
    }

    // MARK: - Process Discovery

    func refreshAudioProcesses() {
        self.audioProcesses = CoreAudioHelpers.runningAudioProcesses()
    }

    func toggleSelectedApp(bundleID: String) {
        if let idx = config.selectedBundleIDs.firstIndex(of: bundleID) {
            config.selectedBundleIDs.remove(at: idx)
        } else {
            config.selectedBundleIDs.append(bundleID)
        }
    }

    // MARK: - Core Audio Process Tap Lifecycle

    func restartTap() {
        stopTap()
        if config.masterEnabled {
            startTap()
        }
    }

    func startTap() {
        stopTap()
        lastError = nil
        permissionHintVisible = false

        let outputDeviceID = CoreAudioHelpers.defaultOutputDeviceID()
        guard outputDeviceID != AudioDeviceID(kAudioObjectUnknown),
              let outputUID = CoreAudioHelpers.deviceUID(for: outputDeviceID) else {
            lastError = "未找到可用的音频输出设备"
            statusText = "无输出设备"
            return
        }

        let devName = CoreAudioHelpers.deviceName(for: outputDeviceID)
        let sr = CoreAudioHelpers.nominalSampleRate(for: outputDeviceID)
        self.currentDeviceName = devName
        self.currentSampleRate = sr
        viper_dsp_set_sample_rate(renderCtx.dsp, sr)
        viper_dsp_reset(renderCtx.dsp)

        // 1. Build CATapDescription
        let tapDesc: CATapDescription
        if config.routingMode == .selectedApps {
            refreshAudioProcesses()
            let targetObjIDs = audioProcesses
                .filter { config.selectedBundleIDs.contains($0.bundleID) }
                .map { $0.objectID }

            if targetObjIDs.isEmpty {
                statusText = "请在“路由”中勾选至少 1 个应用"
                isRunning = false
                return
            }
            tapDesc = CATapDescription(stereoMixdownOfProcesses: targetObjIDs)
        } else {
            // Global tap excluding our own process to prevent any feedback loop
            var selfObjID = CoreAudioHelpers.translatePIDToProcessObjectID(getpid())
            if selfObjID == AudioObjectID(kAudioObjectUnknown) {
                // Touch CoreAudio process list once to ensure HAL client registration completes
                _ = CoreAudioHelpers.runningAudioProcesses()
                selfObjID = CoreAudioHelpers.translatePIDToProcessObjectID(getpid())
            }
            var excluded: [AudioObjectID] = []
            if selfObjID != AudioObjectID(kAudioObjectUnknown) {
                excluded.append(selfObjID)
            }
            tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
            if excluded.isEmpty {
                if #available(macOS 26.0, *) {
                    if let bid = Bundle.main.bundleIdentifier, !bid.isEmpty {
                        tapDesc.bundleIDs = [bid]
                    }
                }
            }
        }

        tapDesc.name = "KuiSheMusic Global Tap"
        tapDesc.uuid = UUID()
        tapDesc.isPrivate = true
        tapDesc.muteBehavior = .mutedWhenTapped

        // 2. Create Process Tap
        var newTapID = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(tapDesc, &newTapID)
        guard tapStatus == noErr, newTapID != AudioObjectID(kAudioObjectUnknown) else {
            handleAudioError("创建系统音频接管失败 (OSStatus \(tapStatus))", status: tapStatus)
            return
        }
        self.tapID = newTapID

        guard let tapUID = CoreAudioHelpers.tapUID(for: newTapID) else {
            stopTap()
            lastError = "无法读取 Tap UID"
            return
        }

        // Count hardware input streams so we never touch the microphone on combo devices (e.g. USB DAC/Headset)
        let hwInputStreams = CoreAudioHelpers.streamCount(for: outputDeviceID, scope: kAudioDevicePropertyScopeInput)
        renderCtx.tapInputBufferOffset = hwInputStreams

        // 3. Create Private Aggregate Device combining Output Device + Process Tap
        let aggUID = "com.kuishe.KuiSheMusic.aggregate.\(UUID().uuidString)"
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "KuiSheMusic Audio Engine",
            kAudioAggregateDeviceUIDKey: aggUID,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [
                [
                    kAudioSubDeviceUIDKey: outputUID
                ]
            ],
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: tapUID,
                    kAudioSubTapDriftCompensationKey: true
                ]
            ]
        ]

        var newAggID = AudioDeviceID(kAudioObjectUnknown)
        let aggStatus = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &newAggID)
        guard aggStatus == noErr, newAggID != AudioDeviceID(kAudioObjectUnknown) else {
            stopTap()
            handleAudioError("创建聚合音频引擎失败 (OSStatus \(aggStatus))", status: aggStatus)
            return
        }
        self.aggregateDeviceID = newAggID

        // Update exact sample rate of aggregate device
        let actualSR = CoreAudioHelpers.nominalSampleRate(for: newAggID)
        self.currentSampleRate = actualSR
        viper_dsp_set_sample_rate(renderCtx.dsp, actualSR)

        // 4. Register Real-Time C-Convention IOProc
        var newIOProcID: AudioDeviceIOProcID? = nil
        let clientPtr = Unmanaged.passUnretained(renderCtx).toOpaque()
        let ioStatus = AudioDeviceCreateIOProcID(newAggID, kuisheAudioIOProc, clientPtr, &newIOProcID)
        guard ioStatus == noErr, let validIOProc = newIOProcID else {
            stopTap()
            handleAudioError("注册实时音频回调失败 (OSStatus \(ioStatus))", status: ioStatus)
            return
        }
        self.ioProcID = validIOProc

        // 5. Explicitly disable hardware microphone streams (if any) on the Aggregate Device
        configureInputStreamUsage(aggDevice: newAggID, ioProc: validIOProc, hwInputStreams: hwInputStreams)

        // 6. Start Audio Engine
        let startStatus = AudioDeviceStart(newAggID, validIOProc)
        guard startStatus == noErr else {
            stopTap()
            handleAudioError("启动音频处理引擎失败 (OSStatus \(startStatus))", status: startStatus)
            return
        }

        installSampleRateListener(on: outputDeviceID)
        isRunning = true
        statusText = "正在接管 · \(Int(actualSR / 1000))kHz"
    }

    private func configureInputStreamUsage(
        aggDevice: AudioDeviceID,
        ioProc: AudioDeviceIOProcID,
        hwInputStreams: Int
    ) {
        guard hwInputStreams > 0 else { return }
        let totalInStreams = CoreAudioHelpers.streamCount(for: aggDevice, scope: kAudioDevicePropertyScopeInput)
        guard totalInStreams > hwInputStreams else { return }

        let byteSize = MemoryLayout<AudioHardwareIOProcStreamUsage>.size
            + (totalInStreams - 1) * MemoryLayout<UInt32>.size
        let rawPtr = UnsafeMutableRawPointer.allocate(
            byteCount: byteSize,
            alignment: MemoryLayout<AudioHardwareIOProcStreamUsage>.alignment
        )
        defer { rawPtr.deallocate() }

        let usagePtr = rawPtr.assumingMemoryBound(to: AudioHardwareIOProcStreamUsage.self)
        usagePtr.pointee.mIOProc = unsafeBitCast(ioProc, to: UnsafeMutableRawPointer.self)
        usagePtr.pointee.mNumberStreams = UInt32(totalInStreams)

        // mStreamIsOn starts right after mNumberStreams
        let streamFlagsOffset = MemoryLayout<AudioHardwareIOProcStreamUsage>.offset(of: \.mStreamIsOn)!
        let flagsPtr = rawPtr.advanced(by: streamFlagsOffset).assumingMemoryBound(to: UInt32.self)
        for i in 0..<totalInStreams {
            flagsPtr[i] = (i < hwInputStreams) ? 0 : 1
        }

        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyIOProcStreamUsage,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectSetPropertyData(aggDevice, &addr, 0, nil, UInt32(byteSize), rawPtr)
    }

    func stopTap() {
        removeSampleRateListener()

        if aggregateDeviceID != AudioDeviceID(kAudioObjectUnknown) {
            if let proc = ioProcID {
                _ = AudioDeviceStop(aggregateDeviceID, proc)
                _ = AudioDeviceDestroyIOProcID(aggregateDeviceID, proc)
                ioProcID = nil
            }
            _ = AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = AudioDeviceID(kAudioObjectUnknown)
        }

        if tapID != AudioObjectID(kAudioObjectUnknown) {
            _ = AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }

        isRunning = false
        inputPeakL = 0; inputPeakR = 0
        outputPeakL = 0; outputPeakR = 0
        gainReductionDB = 0
        statusText = config.masterEnabled ? "已暂停" : "音效总开关已关闭（系统原声直出）"
    }

    private func handleAudioError(_ message: String, status: OSStatus) {
        isRunning = false
        lastError = message
        statusText = "需要系统音频权限或重试"
        // Common permission/TCC error codes or general tap creation failure
        permissionHintVisible = true
    }

    func openSystemAudioPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture") {
            NSWorkspace.shared.open(url)
        } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Core Audio Listeners (Device Hot-Swap & Sample Rate)

    private func installDefaultOutputListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in
                self?.scheduleDeviceSwitchRebuild()
            }
        }
        self.defaultDeviceListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
    }

    private func scheduleDeviceSwitchRebuild() {
        deviceChangeWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let devID = CoreAudioHelpers.defaultOutputDeviceID()
            if devID != AudioDeviceID(kAudioObjectUnknown) {
                self.currentDeviceName = CoreAudioHelpers.deviceName(for: devID)
                self.currentSampleRate = CoreAudioHelpers.nominalSampleRate(for: devID)
            }
            if self.config.masterEnabled {
                self.restartTap()
            }
        }
        deviceChangeWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: item)
    }

    private func installSampleRateListener(on deviceID: AudioDeviceID) {
        removeSampleRateListener()
        observedDeviceID = deviceID
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in
                self?.scheduleDeviceSwitchRebuild()
            }
        }
        sampleRateListenerBlock = block
        AudioObjectAddPropertyListenerBlock(deviceID, &address, DispatchQueue.main, block)
    }

    private func removeSampleRateListener() {
        guard observedDeviceID != AudioDeviceID(kAudioObjectUnknown),
              let block = sampleRateListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(observedDeviceID, &address, DispatchQueue.main, block)
        sampleRateListenerBlock = nil
        observedDeviceID = AudioDeviceID(kAudioObjectUnknown)
    }

    // MARK: - Live Metering & 8D Auto-Orbit Timer

    private func startMeterTimer() {
        let dt: Float = 1.0 / 30.0
        meterTimer = Timer.scheduledTimer(withTimeInterval: Double(dt), repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.config.spatialEnabled && self.config.spatialAutoOrbit {
                    self.orbitOffsetDeg = Self.wrapAngle180(
                        self.orbitOffsetDeg + self.config.spatialOrbitSpeed * 360.0 * dt
                    )
                    self.syncDSPParams()
                }
                guard self.isRunning else { return }
                let m = viper_dsp_get_meters(self.renderCtx.dsp)
                self.inputPeakL = m.inputPeakL
                self.inputPeakR = m.inputPeakR
                self.outputPeakL = m.outputPeakL
                self.outputPeakR = m.outputPeakR
                self.gainReductionDB = m.gainReductionDB
                self.adaptiveBassFreqHz = m.adaptiveBassFreqHz
                self.adaptiveBassGainDB = m.adaptiveBassGainDB
            }
        }
    }
}
