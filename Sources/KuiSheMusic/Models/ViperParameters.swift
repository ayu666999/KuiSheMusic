import Foundation
import AVFoundation
import ViperDSP

// MARK: - ViPER4Android Enums

enum AGCStrength: Int32, CaseIterable, Codable, Identifiable {
    case slight = 0
    case moderate = 1
    case extreme = 2

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .slight: return "轻微"
        case .moderate: return "中等"
        case .extreme: return "极限"
        }
    }
}

enum ViperBassMode: Int32, CaseIterable, Codable, Identifiable {
    case natural = 0
    case pureBassPlus = 1
    case subwoofer = 2

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .natural: return "自然低音"
        case .pureBassPlus: return "纯净低音+"
        case .subwoofer: return "低音炮"
        }
    }
    var subtitle: String {
        switch self {
        case .natural: return "平滑丰满低频"
        case .pureBassPlus: return "心理声学谐波下潜"
        case .subwoofer: return "超重低音冲击力"
        }
    }
}

enum ViperClarityMode: Int32, CaseIterable, Codable, Identifiable {
    case natural = 0
    case ozonePlus = 1
    case xhifi = 2

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .natural: return "自然清晰"
        case .ozonePlus: return "臭氧+"
        case .xhifi: return "XHiFi"
        }
    }
    var subtitle: String {
        switch self {
        case .natural: return "柔和人声提亮"
        case .ozonePlus: return "高频谐波激励"
        case .xhifi: return "极致空气与解析"
        }
    }
}

enum DynamicDeviceType: Int32, CaseIterable, Codable, Identifiable {
    case extremeHeadphoneV2 = 0
    case commonEarphone = 1
    case dynamicInEar = 2
    case highEndOverEar = 3
    case studioMonitor = 4

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .extremeHeadphoneV2: return "AirPods Pro / 极限耳机 v2"
        case .commonEarphone: return "通用入耳耳机"
        case .dynamicInEar: return "高端动圈入耳"
        case .highEndOverEar: return "头戴式大耳"
        case .studioMonitor: return "监听 / 外放音箱"
        }
    }
}

enum AcousticSceneMode: Int32, CaseIterable, Codable, Identifiable {
    case off = 0
    case carCabin = 1
    case liveConcert = 2

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .off: return "纯净直推"
        case .carCabin: return "豪车座舱"
        case .liveConcert: return "演唱会现场"
        }
    }
    var icon: String {
        switch self {
        case .off: return "headphones"
        case .carCabin: return "car.fill"
        case .liveConcert: return "music.mic"
        }
    }
    var subtitle: String {
        switch self {
        case .off: return "无额外声学空间，极致干净直推"
        case .carCabin: return "柏林之声密闭座舱 · 丝绒下潜低频 + 玻璃早期反射（后置抗破音）"
        case .liveConcert: return "宽广体育馆现场 · 4通道丝绒声场 + 空气感巨幕（低频零浑浊）"
        }
    }
}

enum CureStrength: Int32, CaseIterable, Codable, Identifiable {
    case slight = 0
    case moderate = 1
    case extreme = 2

    var id: Int32 { rawValue }
    var title: String {
        switch self {
        case .slight: return "轻微"
        case .moderate: return "中等"
        case .extreme: return "极致"
        }
    }
}

enum BuiltInIRS: String, CaseIterable, Codable, Identifiable {
    case none = "none"
    case carCabinBurmester = "car_cabin"
    case liveConcertArena = "live_concert"
    case bbeSonic = "bbe_sonic"
    case tubeAmp = "tube_amp"
    case studioHall = "studio_hall"
    case customFile = "custom_file"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "未加载"
        case .carCabinBurmester: return "内置：豪车柏林之声车厢 (Car Cabin)"
        case .liveConcertArena: return "内置：演唱会现场直录 (Live Arena)"
        case .bbeSonic: return "内置：BBE 声学激励模型"
        case .tubeAmp: return "内置：复古胆机耳放"
        case .studioHall: return "内置：Hi-Fi 录音室空间"
        case .customFile: return "外部导入 (.irs / .wav)"
        }
    }
}

enum AudioRoutingMode: String, Codable, CaseIterable, Identifiable {
    case globalAll = "global"
    case selectedApps = "selected"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .globalAll: return "接管全部系统音频"
        case .selectedApps: return "仅接管指定应用"
        }
    }
}

// MARK: - Complete ViPER Configuration

struct ViperConfig: Codable, Equatable {
    // Master
    var masterEnabled: Bool = true

    // 1. Playback Gain Control (AGC)
    var agcEnabled: Bool = false
    var agcStrength: AGCStrength = .slight
    var agcMaxGain: Float = 3.0
    var agcThresholdDB: Float = -1.5

    // 2. 10-Band FIREqualizer
    var eqEnabled: Bool = true
    var eqBands: [Float] = [3.0, 2.5, 1.0, -0.5, -0.5, 0.5, 1.5, 2.5, 3.0, 2.5]

    // 3. Convolver (IRS)
    var convolverEnabled: Bool = false
    var builtInIRS: BuiltInIRS = .bbeSonic
    var customIRSPath: String = ""
    var customIRSName: String = ""
    var convolverCrossChannel: Float = 0.15
    var convolverMix: Float = 0.75

    // 4. Field Surround
    var fieldSurroundEnabled: Bool = true
    var fieldSurroundDepth: Float = 0.22
    var fieldSurroundMid: Float = 0.65

    // 5. Differential Surround (Haas)
    var diffSurroundEnabled: Bool = false
    var diffSurroundDelayMs: Float = 5.0

    // 6. Headphone Surround+ (VHS+)
    var vhsEnabled: Bool = false
    var vhsLevel: Int32 = 2

    // 7. Dynamic System
    var dynamicSystemEnabled: Bool = true
    var dynamicDeviceType: DynamicDeviceType = .extremeHeadphoneV2
    var dynamicBass: Float = 0.58

    // 8. ViPER Bass (with Adaptive Frequency & Gain Tracking!)
    var viperBassEnabled: Bool = true
    var viperBassMode: ViperBassMode = .pureBassPlus
    var viperBassFreq: Float = 56.0
    var viperBassGainDB: Float = 10.5
    var viperBassAdaptive: Bool = true

    // 9. ViPER Clarity
    var viperClarityEnabled: Bool = true
    var viperClarityMode: ViperClarityMode = .ozonePlus
    var viperClarityGainDB: Float = 7.5

    // 10. Acoustic Scene Fusion (Car Cabin / Live Concert integrated directly into ViPER!)
    var acousticSceneMode: AcousticSceneMode = .off
    var acousticSceneMix: Float = 0.65

    // 11. FET Amp Compressor (推力引擎), Tube Simulator (6N1J) & Cure Tech+
    var fetEnabled: Bool = true
    var fetDrive: Float = 0.55

    var tubeEnabled: Bool = false
    var tubeWarmth: Float = 0.40

    var cureEnabled: Bool = false
    var cureStrength: CureStrength = .slight

    // 12. 360° Binaural Spatial Audio (Free 360° Radar / 8D Auto-Orbit / AirPods Head Tracking)
    var spatialEnabled: Bool = false
    var spatialAzimuthDeg: Float = 0.0
    var spatialDistance: Float = 0.38
    var spatialSpreadDeg: Float = 58.0
    var spatialRoomAmount: Float = 0.45
    var spatialAutoOrbit: Bool = false
    var spatialOrbitSpeed: Float = 0.18
    var spatialHeadTracking: Bool = false

    // 13. Master Gate (-1.0 dBFS default prevents AirPods Pro AAC inter-sample clipping!)
    var outputGainDB: Float = 0.0
    var channelBalance: Float = 0.0
    var outputLimitDB: Float = -1.0

    // Routing
    var routingMode: AudioRoutingMode = .globalAll
    var selectedBundleIDs: [String] = []

    static let eqBandLabels = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    func toCParams(bypass: Bool, effectiveAzimuthDeg: Float? = nil) -> ViperDSPParams {
        var p = ViperDSPParams()
        p.masterEnabled = masterEnabled
        p.bypass = bypass

        p.agcEnabled = agcEnabled
        p.agcStrength = agcStrength.rawValue
        p.agcMaxGain = agcMaxGain
        p.agcThresholdDB = agcThresholdDB

        p.eqEnabled = eqEnabled
        let safeBands = eqBands.count == 10 ? eqBands : Array(repeating: 0, count: 10)
        p.eqBands = (
            safeBands[0], safeBands[1], safeBands[2], safeBands[3], safeBands[4],
            safeBands[5], safeBands[6], safeBands[7], safeBands[8], safeBands[9]
        )

        p.convolverEnabled = convolverEnabled && builtInIRS != .none
        p.convolverCrossChannel = convolverCrossChannel
        p.convolverMix = convolverMix

        p.fieldSurroundEnabled = fieldSurroundEnabled
        p.fieldSurroundDepth = fieldSurroundDepth
        p.fieldSurroundMid = fieldSurroundMid

        p.diffSurroundEnabled = diffSurroundEnabled
        p.diffSurroundDelayMs = diffSurroundDelayMs

        p.vhsEnabled = vhsEnabled
        p.vhsLevel = vhsLevel

        p.dynamicSystemEnabled = dynamicSystemEnabled
        p.dynamicDeviceType = dynamicDeviceType.rawValue
        p.dynamicBass = dynamicBass

        p.viperBassEnabled = viperBassEnabled
        p.viperBassMode = viperBassMode.rawValue
        p.viperBassFreq = viperBassFreq
        p.viperBassGainDB = viperBassGainDB
        p.viperBassAdaptive = viperBassAdaptive

        p.viperClarityEnabled = viperClarityEnabled
        p.viperClarityMode = viperClarityMode.rawValue
        p.viperClarityGainDB = viperClarityGainDB

        p.acousticSceneMode = acousticSceneMode.rawValue
        p.acousticSceneMix = acousticSceneMix

        p.fetEnabled = fetEnabled
        p.fetDrive = fetDrive

        p.tubeEnabled = tubeEnabled
        p.tubeWarmth = tubeWarmth

        p.cureEnabled = cureEnabled
        p.cureStrength = cureStrength.rawValue

        p.spatialEnabled = spatialEnabled
        p.spatialAzimuthDeg = effectiveAzimuthDeg ?? spatialAzimuthDeg
        p.spatialDistance = spatialDistance
        p.spatialSpreadDeg = spatialSpreadDeg
        p.spatialRoomAmount = spatialRoomAmount

        p.outputGainDB = outputGainDB
        p.channelBalance = channelBalance
        p.outputLimitDB = outputLimitDB
        return p
    }
}

// MARK: - Presets

struct ViperPreset: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var subtitle: String
    var isBuiltIn: Bool
    var config: ViperConfig

    static let builtInPresets: [ViperPreset] = [
        ViperPreset(
            id: "viper_signature",
            name: "蝰蛇招牌 · 马力全开",
            subtitle: "主力全能模式：自适应追频低音 + 融合声场(豪车/演唱会/360°) + AirPods抗破音",
            isBuiltIn: true,
            config: ViperConfig()
        ),
        ViperPreset(
            id: "viper_deep_bass",
            name: "超重低音炮 (纯净抗破音)",
            subtitle: "自适应次八度低音炮 + 强动态鼓点 + 清晰人声不糊",
            isBuiltIn: true,
            config: {
                var c = ViperConfig()
                c.eqEnabled = true
                c.eqBands = [4.5, 3.5, 1.5, -1.0, -1.0, 0.5, 1.5, 2.5, 3.0, 2.5]
                c.dynamicSystemEnabled = true
                c.dynamicDeviceType = .extremeHeadphoneV2
                c.dynamicBass = 0.72
                c.viperBassEnabled = true
                c.viperBassMode = .subwoofer
                c.viperBassFreq = 50.0
                c.viperBassGainDB = 13.5
                c.viperBassAdaptive = true
                c.viperClarityEnabled = true
                c.viperClarityMode = .ozonePlus
                c.viperClarityGainDB = 8.0
                c.fetEnabled = true
                c.fetDrive = 0.65
                c.outputLimitDB = -1.2
                return c
            }()
        ),
        ViperPreset(
            id: "crystal_vocal",
            name: "清澈女毒 · 极致解析",
            subtitle: "XHiFi 空气感重建 + 胆机微暖 + 人声贴耳",
            isBuiltIn: true,
            config: {
                var c = ViperConfig()
                c.eqEnabled = true
                c.eqBands = [1.5, 1.0, -0.5, 0.5, 2.5, 3.5, 4.0, 3.5, 4.0, 4.5]
                c.dynamicSystemEnabled = true
                c.dynamicDeviceType = .dynamicInEar
                c.dynamicBass = 0.25
                c.viperBassEnabled = true
                c.viperBassMode = .natural
                c.viperBassFreq = 60.0
                c.viperBassGainDB = 5.0
                c.viperBassAdaptive = true
                c.viperClarityEnabled = true
                c.viperClarityMode = .xhifi
                c.viperClarityGainDB = 9.5
                c.fetEnabled = true
                c.fetDrive = 0.40
                c.tubeEnabled = true
                c.tubeWarmth = 0.42
                c.fieldSurroundEnabled = false
                return c
            }()
        ),
        ViperPreset(
            id: "warm_tube_hifi",
            name: "6N1J 胆机暖声",
            subtitle: "模拟耳放温暖感 · 饱满弹性 · 久听不累",
            isBuiltIn: true,
            config: {
                var c = ViperConfig()
                c.eqEnabled = true
                c.eqBands = [2.5, 2.0, 1.0, 0.5, 0.5, 0.0, 0.5, 1.5, 2.0, 1.5]
                c.convolverEnabled = true
                c.builtInIRS = .tubeAmp
                c.convolverMix = 0.65
                c.convolverCrossChannel = 0.20
                c.dynamicSystemEnabled = true
                c.dynamicDeviceType = .highEndOverEar
                c.dynamicBass = 0.35
                c.viperBassEnabled = true
                c.viperBassMode = .natural
                c.viperBassFreq = 58.0
                c.viperBassGainDB = 7.5
                c.viperBassAdaptive = true
                c.viperClarityEnabled = true
                c.viperClarityMode = .natural
                c.viperClarityGainDB = 4.5
                c.fetEnabled = true
                c.fetDrive = 0.42
                c.tubeEnabled = true
                c.tubeWarmth = 0.68
                c.cureEnabled = true
                c.cureStrength = .slight
                c.fieldSurroundEnabled = false
                return c
            }()
        ),
        ViperPreset(
            id: "flat_reference",
            name: "原声直通 (全部归零)",
            subtitle: "关闭所有特效 · 干净监听基准",
            isBuiltIn: true,
            config: {
                var c = ViperConfig()
                c.eqEnabled = false
                c.eqBands = Array(repeating: 0, count: 10)
                c.convolverEnabled = false
                c.acousticSceneMode = .off
                c.spatialEnabled = false
                c.fieldSurroundEnabled = false
                c.diffSurroundEnabled = false
                c.vhsEnabled = false
                c.dynamicSystemEnabled = false
                c.viperBassEnabled = false
                c.viperClarityEnabled = false
                c.fetEnabled = false
                c.tubeEnabled = false
                c.cureEnabled = false
                c.agcEnabled = false
                return c
            }()
        )
    ]

    static let eqQuickCurves: [(name: String, bands: [Float])] = [
        ("平坦", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        ("蝰蛇推荐", [2.5, 2.0, 1.0, 0.0, -0.5, 0.5, 1.5, 2.0, 2.5, 2.0]),
        ("重低音", [6.0, 5.0, 3.5, 1.0, -0.5, 0.0, 0.5, 1.5, 2.0, 1.5]),
        ("流行", [1.5, 2.5, 2.0, 0.5, -0.5, 0.5, 2.0, 2.5, 2.0, 1.5]),
        ("摇滚", [4.5, 3.5, 1.5, -1.0, -1.5, 0.5, 2.5, 3.5, 4.0, 3.5]),
        ("人声", [-1.5, -1.0, 0.0, 1.5, 3.0, 3.5, 3.0, 2.0, 1.5, 1.0]),
        ("电子", [5.0, 4.0, 1.5, 0.0, -1.5, 0.0, 1.5, 3.5, 4.5, 4.0]),
        ("古典", [1.0, 1.0, 0.5, 0.0, 0.0, 0.5, 1.0, 1.5, 2.5, 3.0])
    ]
}

// MARK: - IRS Impulse Response Generator & Loader

enum IRSLoader {
    /// Generates built-in high-quality acoustic impulse responses so Convolver works out-of-the-box.
    static func synthesizeBuiltIn(_ type: BuiltInIRS, sampleRate: Double) -> (left: [Float], right: [Float])? {
        let sr = max(sampleRate, 44100.0)
        switch type {
        case .none, .customFile:
            return nil

        case .carCabinBurmester:
            // Luxury Car Cabin Acoustic IR (~135ms @ 48kHz):
            // 1. Direct clean driver arrival + pressurized cabin sub-bass bloom (42-68 Hz)
            // 2. Asymmetric windshield / side-glass / rear-deck stereo early reflections (2.5ms..34ms)
            // 3. Velvety leather-damped micro-decay tail (spacious, expensive, ZERO metallic ring!)
            let len = min(Int(sr * 0.135), 8192)
            var l = [Float](repeating: 0, count: len)
            var r = [Float](repeating: 0, count: len)
            l[0] = 0.78
            r[0] = 0.78

            // Cabin-gain pressurized sub-bass body resonance (~48Hz + 72Hz, phase-coherent mono center)
            for i in 1..<min(len, Int(sr * 0.055)) {
                let t = Double(i) / sr
                let env = exp(-t * 68.0) * (1.0 - exp(-t * 320.0))
                let subBody = Float((sin(2.0 * .pi * 48.0 * t) * 0.016 + sin(2.0 * .pi * 76.0 * t) * 0.009) * env)
                l[i] += subBody
                r[i] += subBody
            }

            // Realistic car cabin early reflections: (timeMs, gainL, gainR)
            // Windshield, dashboard bounce, A-pillar tweeters, left/right door glass, rear parcel shelf
            let cabinTaps: [(Double, Float, Float)] = [
                (2.4, 0.14, 0.09),
                (3.9, 0.08, 0.15),
                (6.1, 0.13, -0.07),
                (8.7, -0.06, 0.12),
                (11.8, 0.11, 0.08),
                (15.2, 0.07, -0.10),
                (19.6, -0.08, 0.09),
                (24.8, 0.075, 0.065),
                (31.5, 0.055, -0.06),
                (39.0, -0.045, 0.05),
                (48.5, 0.038, 0.032),
                (60.0, -0.028, 0.030)
            ]
            for (ms, gL, gR) in cabinTaps {
                let idx = Int(ms * 0.001 * sr)
                if idx > 1 && idx < len - 6 {
                    // Warm 5-tap Gaussian kernel simulates glass + leather absorption
                    let k: [Float] = [0.10, 0.24, 0.32, 0.24, 0.10]
                    for j in 0..<5 {
                        l[idx + j] += gL * k[j]
                        r[idx + j] += gR * k[j]
                    }
                }
            }

            // Velvet micro-diffused cabin air tail (deterministic LCG noise, heavily low-passed)
            var seed: UInt64 = 0x5649504552434152
            var lpL: Float = 0, lpR: Float = 0
            let tailStart = Int(sr * 0.014)
            for i in tailStart..<len {
                let t = Double(i - tailStart) / sr
                let env = Float(exp(-t * 34.0) * 0.018)
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let nL = (Float(Int32(truncatingIfNeeded: seed >> 33)) / Float(Int32.max))
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let nR = (Float(Int32(truncatingIfNeeded: seed >> 33)) / Float(Int32.max))
                lpL = lpL * 0.72 + nL * 0.28
                lpR = lpR * 0.72 + nR * 0.28
                l[i] += lpL * env
                r[i] += lpR * env
            }
            return (l, r)

        case .liveConcertArena:
            // Wide Live Concert / iPhone Golden-Seat Recording Acoustic IR (~260ms @ 48kHz):
            // 1. Strong PA direct arrival + floor-coupled sub-bass pressure
            // 2. Wide stereo arena side-wall & balcony early reflections (8ms..85ms)
            // 3. Expansive, silky damped hall air tail (260ms) that makes vocals & guitars soar!
            let len = min(Int(sr * 0.260), 14336)
            var l = [Float](repeating: 0, count: len)
            var r = [Float](repeating: 0, count: len)
            l[0] = 0.74
            r[0] = 0.74

            // PA subwoofer floor-coupling low-end bloom (~44Hz)
            for i in 1..<min(len, Int(sr * 0.075)) {
                let t = Double(i) / sr
                let env = exp(-t * 42.0) * (1.0 - exp(-t * 240.0))
                let paSub = Float((sin(2.0 * .pi * 44.0 * t) * 0.015 + sin(2.0 * .pi * 64.0 * t) * 0.008) * env)
                l[i] += paSub
                r[i] += paSub
            }

            // Wide stadium / theater early reflections
            let hallTaps: [(Double, Float, Float)] = [
                (8.2, 0.15, 0.06),
                (11.4, 0.05, 0.16),
                (16.8, -0.12, 0.09),
                (21.5, 0.10, -0.13),
                (28.3, 0.11, 0.07),
                (35.6, -0.08, 0.11),
                (44.2, 0.09, -0.07),
                (53.8, -0.07, 0.08),
                (66.5, 0.065, 0.055),
                (81.0, -0.05, 0.06)
            ]
            for (ms, gL, gR) in hallTaps {
                let idx = Int(ms * 0.001 * sr)
                if idx > 2 && idx < len - 6 {
                    let k: [Float] = [0.12, 0.24, 0.28, 0.24, 0.12]
                    for j in 0..<5 {
                        l[idx + j] += gL * k[j]
                        r[idx + j] += gR * k[j]
                    }
                }
            }

            // Expansive silky stereo concert bloom (progressively air-damped high frequencies)
            var seed: UInt64 = 0x4C49564548414C4C
            var lpL: Float = 0, lpR: Float = 0
            let tailStart = Int(sr * 0.022)
            for i in tailStart..<len {
                let t = Double(i - tailStart) / sr
                let env = Float(exp(-t * 15.5) * 0.019)
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let nL = (Float(Int32(truncatingIfNeeded: seed >> 33)) / Float(Int32.max))
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let nR = (Float(Int32(truncatingIfNeeded: seed >> 33)) / Float(Int32.max))
                // Air absorption gets slightly warmer as the tail decays
                let damp: Float = min(0.84, Float(0.62 + t * 0.9))
                lpL = lpL * damp + nL * (1.0 - damp)
                lpR = lpR * damp + nR * (1.0 - damp)
                l[i] += lpL * env
                r[i] += lpR * env
            }
            return (l, r)

        case .bbeSonic:
            // Classic BBE Sonic Maximizer-inspired phase-aligned clarity + tight bass contour IR (512 samples)
            let len = 512
            var l = [Float](repeating: 0, count: len)
            var r = [Float](repeating: 0, count: len)
            let center = 64
            l[center] = 0.85
            r[center] = 0.85
            // Subtle time-aligned low-band delay + crisp high-frequency transient lead
            for i in 0..<len {
                let n = Double(i - center)
                let win = 0.5 * (1.0 - cos(2.0 * .pi * Double(i) / Double(len - 1)))
                // Tight low-end warmth tail slightly delayed (2ms)
                let lowPhase = (Double(i) - Double(center + Int(sr * 0.0018)))
                let lowSinc = lowPhase == 0 ? 1.0 : sin(2.0 * .pi * 110.0 * lowPhase / sr) / (2.0 * .pi * 110.0 * lowPhase / sr)
                // Airy HF sparkle slight lead
                let hiPhase = n + 1.5
                let hiSinc = hiPhase == 0 ? 1.0 : sin(2.0 * .pi * 7500.0 * hiPhase / sr) / (2.0 * .pi * 7500.0 * hiPhase / sr)
                let val = Float((0.06 * lowSinc - 0.045 * hiSinc) * win)
                l[i] += val
                r[i] += val
            }
            l[center - 1] += 0.14
            r[center - 1] += 0.14
            return (l, r)

        case .tubeAmp:
            // Warm vintage tube headphone amplifier coloration + ultra-subtle transformer body (1024 samples)
            let len = 1024
            var l = [Float](repeating: 0, count: len)
            var r = [Float](repeating: 0, count: len)
            l[0] = 0.82
            r[0] = 0.82
            // Warm exponential transformer resonance tail
            for i in 1..<len {
                let t = Double(i) / sr
                let env = exp(-t * 145.0)
                let body = sin(2.0 * .pi * 85.0 * t) * 0.018 + cos(2.0 * .pi * 240.0 * t) * 0.012
                let sheen = sin(2.0 * .pi * 3200.0 * t) * exp(-t * 450.0) * 0.014
                l[i] = Float((body + sheen) * env)
                r[i] = Float((body - sheen * 0.35 + sheen * 0.65) * env)
            }
            return (l, r)

        case .studioHall:
            // Natural Hi-Fi Listening Room / Mastering Studio early reflections (4096 samples ~85ms)
            let len = 4096
            var l = [Float](repeating: 0, count: len)
            var r = [Float](repeating: 0, count: len)
            l[0] = 0.84
            r[0] = 0.84

            // Early reflections (timeMs, gainL, gainR)
            let taps: [(Double, Float, Float)] = [
                (4.2, 0.16, 0.08),
                (6.8, 0.07, 0.15),
                (11.3, 0.12, -0.09),
                (15.7, -0.08, 0.11),
                (21.4, 0.09, 0.07),
                (28.9, -0.06, 0.08),
                (37.2, 0.06, -0.05),
                (48.5, 0.04, 0.045),
                (62.0, -0.03, 0.03)
            ]
            for (ms, gL, gR) in taps {
                let idx = Int(ms * 0.001 * sr)
                if idx > 0 && idx < len - 4 {
                    // Slight 3-tap low-pass smoothing per reflection so it sounds like wood/acoustic panels
                    l[idx] += gL * 0.5
                    l[idx + 1] += gL * 0.35
                    l[idx + 2] += gL * 0.15
                    r[idx] += gR * 0.5
                    r[idx + 1] += gR * 0.35
                    r[idx + 2] += gR * 0.15
                }
            }
            return (l, r)
        }
    }

    /// Loads external .irs (WAV container) / .wav / .aiff file and converts/resamples to target sample rate.
    static func loadExternalFile(url: URL, targetSampleRate: Double) throws -> (left: [Float], right: [Float]) {
        // AVAudioFile recognizes .wav/.aiff/.caf; V4A .irs files are standard RIFF WAV files with .irs extension.
        // If extension is .irs, copy to a temporary .wav URL so ExtAudioFile / AVAudioFile opens it cleanly.
        var readableURL = url
        var tempCopy: URL? = nil
        if url.pathExtension.lowercased() == "irs" {
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent("kuishe_ir_\(UUID().uuidString).wav")
            try FileManager.default.copyItem(at: url, to: tmp)
            readableURL = tmp
            tempCopy = tmp
        }
        defer {
            if let tmp = tempCopy {
                try? FileManager.default.removeItem(at: tmp)
            }
        }

        let file = try AVAudioFile(forReading: readableURL)
        let srcFormat = file.processingFormat
        let srcFrames = AVAudioFrameCount(min(file.length, 48000 * 2)) // Cap at 2 seconds
        guard let srcBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: srcFrames) else {
            throw NSError(domain: "IRSLoader", code: -1, userInfo: [NSLocalizedDescriptionKey: "无法分配音频缓冲"])
        }
        try file.read(into: srcBuffer, frameCount: srcFrames)

        // Convert to stereo non-interleaved float32 at targetSampleRate
        guard let dstFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 2,
            interleaved: false
        ) else {
            throw NSError(domain: "IRSLoader", code: -2, userInfo: [NSLocalizedDescriptionKey: "无法创建目标音频格式"])
        }

        let ratio = targetSampleRate / srcFormat.sampleRate
        let dstCapacity = AVAudioFrameCount(max(Double(srcBuffer.frameLength) * ratio + 64, 64))
        guard let dstBuffer = AVAudioPCMBuffer(pcmFormat: dstFormat, frameCapacity: dstCapacity),
              let converter = AVAudioConverter(from: srcFormat, to: dstFormat) else {
            throw NSError(domain: "IRSLoader", code: -3, userInfo: [NSLocalizedDescriptionKey: "无法初始化采样率转换器"])
        }

        var fed = false
        var convertError: NSError?
        converter.convert(to: dstBuffer, error: &convertError) { _, outStatus in
            if fed {
                outStatus.pointee = .endOfStream
                return nil
            }
            fed = true
            outStatus.pointee = .haveData
            return srcBuffer
        }
        if let err = convertError { throw err }

        let count = Int(min(dstBuffer.frameLength, 16384))
        guard count > 0, let channelData = dstBuffer.floatChannelData else {
            throw NSError(domain: "IRSLoader", code: -4, userInfo: [NSLocalizedDescriptionKey: "脉冲响应文件为空"])
        }

        let left = Array(UnsafeBufferPointer(start: channelData[0], count: count))
        let right = Array(UnsafeBufferPointer(start: channelData[1], count: count))
        return (left, right)
    }
}
