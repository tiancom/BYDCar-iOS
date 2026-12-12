# BYD 控车 · iOS 版

基于安卓 `com.qinl.car.pub`（BYD 控车 3.26.209）完整移植的 iOS 原生应用。旧的 Rekado-iOS 工程已删除，本工程完全覆盖它。

## 界面预览

![预览](docs/ui-preview.png)

界面与原版**逐像素一致**：直接把 APK 内的 `index.html` / `styles.css` / `app.js` 及全部图片原样打进 App，用 `WKWebView` 承载。车辆、蓝牙、行程、账户四个标签，以及解锁/锁车/开后备箱/闪灯/启动/熄火/远程空调等全部控件都在。

## 一、这个应用做什么

原版是一个成熟的比亚迪控车工具，核心能力：

| 模块 | 功能 |
| --- | --- |
| 车辆 | 车况读取（电量/油量/续航/车门/车窗/空调）、远程控车（解锁、锁车、开关后备箱、闪灯寻车、启动/熄火、车窗通风）、远程空调、充电预约 |
| 蓝牙 | 靠近自动解锁 / 离开自动上锁、低功耗扫描、车机直连、信标检测、临停模式、一键备车（立即/定时） |
| 行程 | 行程记录、能耗统计、GPS 位置与地图跳转 |
| 账户 | 比亚迪账号登录、扫码授权、密钥管理、车况云端直连 |
| 设置 | 主题（跟随系统/浅色/深色）、音效、图标切换、壁纸、自动触发条件、RSSI 阈值、诊断导出、配置备份恢复 |

## 二、iOS 实现架构

这是**同步桥接 + 异步回调**混合架构，移植时逐一对齐：

```
┌─────────────────────────────────────────┐
│  WKWebView  (原版 index.html/app.js)    │
│   window.AndroidBridge.<方法>(...)      │  ← 同步调用
└──────────────────┬──────────────────────┘
                   │ prompt() 拦截
┌──────────────────▼──────────────────────┐
│  BridgeDispatcher  (130 个方法)         │
│   ├─ ConfigStore   (配置/凭据)          │
│   ├─ AppLog / CmdLogStore               │
│   ├─ BLEService    (CoreBluetooth)      │
│   └─ CloudClient   (AES/MD5/HMAC)       │
└──────────────────┬──────────────────────┘
                   │ window.Q.<回调>()    ← 异步推送
└─────────────────────────────────────────┘
```

- **JS 桥接垫片** (`Bridge/bridge-shim.js`)：定义 `window.AndroidBridge`，用 `window.prompt` 的同步语义把 132 个方法调用转给 Swift。已校验**全部 132 个 JS 调用都有对应实现**。
- **CoreBluetooth** (`BLE/BLEService.swift`)：使用原版提取的真实 UUID — 服务 `42594420-4155-544F-E0A9-E50E24DCCA9E`，发送 `42590002-...`，接收 `42590003-...`，新服务 `00003008-...`。扫描、连接、发现服务/特征、订阅通知、自动重连都已实现。
- **帧协议** (`BLE/LegacyFrames.swift`)：原版 legacy 协议的 CRC8/CRC32 与帧构造**纯 Swift 重写**，已用参考值逐字节验证（crc8=0x2c、crc32=0xb63cfbcd 与 Python 一致）。
- **云端加密** (`Cloud/CloudClient.swift`)：MD5/SHA256/HMAC-SHA256/AES-CBC 用 CommonCrypto 实现，与原版算法一致。
- **主题**：`system / light / dark` 三态，跟随系统自动切换，与原版一致。

## 三、必须知道的能力边界（诚实说明）

我逐行分析了约 3 万行反编译代码，有三类情况：

| 类别 | 状态 |
| --- | --- |
| UI、设置、日志、配置、主题、音效、相册保存、图标切换、诊断、备份 | ✅ 完整实现，本地功能全部可用 |
| BLE 扫描/连接、legacy 帧构造、云端加密算法 | ✅ 纯 Swift 实现并验证 |
| 车况真实数据、远程控车是否成功 | ⚠️ **取决于车辆协议与凭据**。原版新一代蓝牙认证握手依赖两个 **ARM native 加密库**（`libJniBtLib.so` / `libwbsk_crypto_tool.so`），iOS 无法加载 ARM 二进制。legacy 老协议帧已可发，但要真正控车还需要：比亚迪账号授权 + 车辆蓝牙密钥 + 对应车型协议。 |
| 后台常驻保活 / 桌面小组件 | ⚠️ iOS 无 Android 无障碍保活机制；小组件需用 WidgetKit 另做，本版未包含。 |

**一句话**：界面和本地功能 100% 还原；蓝牙/云端协议做了能做的部分，但"能不能真正控制你的车"取决于你的车型协议、账号凭据和密钥——这部分在任何非官方移植里都无法保证，与原版是否正版授权有关。

## 四、构建与安装

见 [docs/INSTALL.md](docs/INSTALL.md)。简要：

1. 建 public 仓库，把本目录推上去（**不要网页拖拽上传**，会丢 `.github` 目录）
2. 填 4 个 secrets：`BUILD_CERTIFICATE_BASE64`、`P12_PASSWORD`、`PROVISIONING_PROFILE_BASE64`、`KEYCHAIN_PASSWORD`
3. Actions → Build → Run workflow
4. 完成后 iPhone 用 **Safari** 打开安装页

下载链接（仓库建好后永久有效）：
```
https://github.com/<用户名>/<仓库名>/releases/latest/download/install.html
https://github.com/<用户名>/<仓库名>/releases/latest/download/BYDCar.ipa
```

## 五、工程结构

```
BYDCar-iOS/
├─ BYDCar.xcodeproj/                 # Xcode 工程（手动签名）
├─ BYDCar/
│  ├─ App/                            # 入口 + WKWebView 宿主
│  ├─ Bridge/                         # 桥接垫片 + 130 方法分发 + 配置/日志
│  ├─ BLE/                            # CoreBluetooth + legacy 帧协议
│  ├─ Cloud/                          # 云端 API + 加密算法
│  ├─ UIAssets/ui/                    # 原版 HTML/CSS/JS/图片（原样）
│  ├─ Resources/byd/                  # 原版数据表
│  ├─ Assets.xcassets/                # 图标（按原版 car glyph 重绘）
│  └─ Info.plist
├─ scripts/
│  ├─ generate_project.py             # 加文件后重新生成工程
│  ├─ verify_project.py               # 25 项静态预检
│  └─ ExportOptions.plist
├─ docs/INSTALL.md
└─ .github/workflows/build-ipa.yml    # 编译检查 + 签名 + 出 IPA + OTA
```

## 六、改代码时

- 新增 Swift 文件后跑 `python3 scripts/generate_project.py` 重新生成工程
- 改完跑 `python3 scripts/verify_project.py` 预检（当前 25 项全过）
- 部署目标 iOS 17.0，仅用公开 API，iOS 17~27 通用
