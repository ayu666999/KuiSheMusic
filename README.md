# KuiSheMusic · macOS 蝰蛇级系统全局音效引擎

基于 macOS 14.2+ 原生 **Core Audio Process Taps API** 与 **C++ 17 无锁实时三分频 DSP 内核** 打造的常驻菜单栏全局音效工具。无需安装虚拟声卡驱动、无需 Root/关闭 SIP，退出软件即无缝恢复系统原声。

## 核心特性

- **系统音频全局接管 & 分应用路由**：支持接管全系统音频（自动排除自身，杜绝回环啸叫），或勾选仅对指定音乐软件（Apple Music / 网易云 / Spotify / 浏览器等）生效；自动跟随耳机/AirPods 热插拔切换并禁用硬件麦克风通道，防止蓝牙音质降级。
- **三分频无锁 C++ 实时蝰蛇 DSP 内核** (`Sources/ViperDSP`)：
  - **Linkwitz-Riley 24dB/oct 三分频隔离**：低音独立压缩与软拐点饱和，震撼低频不压人声。
  - **ViPER Bass & 自适应低音追频（Auto-Bass）**：支持自然低音 / 纯净低音+（MaxxBass 心理声学谐波）/ 低音炮（锁相次八度合成器），并实时追踪当前歌曲低音主频（36–96 Hz）与低中频能量比，自动调节频率与增益防破音。
  - **ViPER Clarity**：自然 / 臭氧+（高频谐波激励）/ XHiFi（空气感重建）+ BBE 相位对齐。
  - **声场融合（一键叠加）**：后置 4 通道 Hadamard FDN 丝绒声场引擎（`纯净直推` / `豪车座舱` / `演唱会现场`），125 Hz 高通隔离确保低音零浑浊。
  - **360° 空间音频 + 8D 自动环绕 + AirPods 原生头部追踪**：Woodworth 双耳微秒级 ITD + 频率相关头部遮蔽 ILD + 前后耳廓声谱建模 + 交互式 360° 声场雷达盘 + `CMHeadphoneMotionManager` 头部追踪。
  - **完整经典模块**：10 段均衡器（FIREqualizer）、vDSP FFT 脉冲卷积器（支持导入 `.irs` / `.wav`）、动态系统（含 AirPods Pro 抗破音优化）、FET 推力压缩、6N1J 电子管模拟、Cure Tech+ 听觉保护、回放增益控制（AGC）与 `-1.0 dBFS` 蓝牙 AAC 抗样本间削波前瞻砖墙限幅器。
- **分模式自动记忆**：在任意模式内调整的参数都会自动持久化保存，切换模式不会丢失原有配置，并支持一键恢复单个模式默认值与保存自定义预设。

## 快速构建与安装

要求：macOS 14.2+、Xcode / Swift 6+。

```bash
./scripts/build_app.sh
```

脚本会自动完成 Release 编译、生成应用图标、打包 `KuiSheMusic.app`、代码签名并安装至 `/Applications/KuiSheMusic.app`。
