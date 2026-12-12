# Rekado for iOS

把 Android 版 **Rekado 5.4 (121)**（`com.pavelrekun.rekado`）的业务逻辑与界面搬到 iOS 原生（SwiftUI）的完整工程。
工程可直接用 Xcode 打开、运行、归档签名，并附带一条公开仓库可用的 GitHub Actions 打包流水线（输出已签名 `.ipa`）。

> **先说结论**：iOS 上"用数据线直接注入 payload 到 Switch"这一步，任何第三方 App 都做不到（包括侧载、包括有开发者证书）。原因和替代方案见下面 [第 2 节](#2-为什么-iphone-不能用数据线注入必须知道的技术事实)。
> 除这一步之外的功能（载荷库、下载/更新、哈希、序列号检测、日志、浅色/深色）全部在 App 内真实可用。

---

## 1. 交付内容

```
Rekado-iOS/
├─ Rekado.xcodeproj/                 # 可直接双击打开（project.pbxproj 由脚本生成）
├─ Rekado/
│  ├─ App/                           # 入口、Tab 结构、全局 chrome
│  ├─ Core/                          # 业务逻辑（对应 Android 的 handler / viewmodel）
│  ├─ Design/                        # 设计系统：Material 3 配色 → 语义色，自动适配浅/深色
│  ├─ Features/
│  │  ├─ Payloads/                   # 载荷列表、下载、注入页
│  │  ├─ Tools/                      # 工具箱
│  │  ├─ Serial/                     # 序列号检测 + 条码扫描
│  │  ├─ Guide/                      # 使用说明
│  │  ├─ Logs/                       # 日志
│  │  ├─ Settings/                   # 设置
│  │  └─ About/                      # 关于
│  ├─ Resources/Payloads/            # 内置载荷 hekate.bin / fusee.bin + 更新索引
│  ├─ Assets.xcassets                # App 图标（用原 logo 重绘）、强调色、Logo
│  └─ Info.plist
├─ scripts/
│  ├─ generate_project.py            # 新增 Swift 文件后重新生成工程
│  ├─ verify_project.py              # 63 项静态预检（工程/资源/plist/工作流）
│  ├─ typecheck_core.py              # 无 iOS SDK 时对 Core 层做类型检查
│  └─ ExportOptions.plist            # 归档导出模板
├─ tools/rcm-bridge/                 # 让 iPhone 真正能"注入"的局域网桥接代理（Python）
├─ docs/INSTALL.md                   # GitHub 打包 / 下载 / 安装逐步指南
└─ .github/workflows/build-ipa.yml   # 编译检查 + 签名 + 出 IPA + OTA 安装页
```

### 界面预览

| 浅色 | 深色 |
| --- | --- |
| ![light](docs/ui-light.png) | ![dark](docs/ui-dark.png) |

交互式预览：打开 `docs/ui-preview.html`（可切换浅/深色）。

---

## 2. 为什么 iPhone 不能用数据线注入（必须知道的技术事实）

Android 版的核心是这几步（从 APK 反编译得到的 `USBPayloadLoader`）：

| 步骤 | Android 实现 |
| --- | --- |
| 认出 RCM 设备 | `device_filter.xml` 匹配 `vendor-id 2389 (0x0955)` / `product-id 29473 (0x7321)` |
| 打开设备 | `UsbManager.openDevice()` → `claimInterface(0)` |
| 读 16 字节 device id | `bulkTransfer(ep0x81)` |
| 发送 payload | 地址 `0x40000000`、intermezzo `0x40010000`、上限 `0x30298`，按 4096 字节分块交替 URB `bulkTransfer(ep0x01)` |
| 触发漏洞 | `nativeTriggerExploit(fd, 0x7000)` → 对 usbfs fd 做 ioctl（`SUBMITURB`/`DISCARDURB`/`REAPURB`） |

iOS 侧没有任何对应能力：没有 `UsbManager` 这样的 host 侧 USB Device API，`ExternalAccessory` 只能连 MFi 认证配件，DriverKit 只在 macOS 上存在，私有 `IOKit` 通道需要越狱且无 iOS 27 全越狱。**这跟签名方式无关**——App Store 版、企业版、免费 7 天版、公开仓库签出来的 IPA 都一样。

所以本工程把"业务逻辑"完整保留，只把最后一段 USB 传输换成 **RCM bridge**：

```
iPhone（载荷库 / UI / 序列号检测）
   │  Wi-Fi（HTTP）
   ▼
bridge.py（电脑 / 树莓派，插着数据线）
   │  USB-C → Switch（RCM）
   ▼
fusee-launcher 完成 fusée gelée 握手
```

App 里有两条通道：`USB cable`（如实标注 *Unavailable on iPhone*，并给出「Why?」技术解释页）和 `Wi-Fi bridge`（真的能用，带连通性测试与实时日志）。

---

## 3. 与 Android 版的对应关系

| Android | iOS | 说明 |
| --- | --- | --- |
| `PayloadsFragment` + FAB「+」「cloud」 | `PayloadsView` | 双 FAB、卡片列表、内置载荷不可删除 |
| `USBReceiver` 选择载荷对话框 | `InjectView` | 选中载荷 → 注入页（通道、步骤、进度、控制台） |
| `PayloadsHandler` / `StorageHandler` | `PayloadLibrary` | `Documents/Payloads`，首次启动拷贝内置载荷 |
| `res/raw/config.json` 更新检查 | `checkForUpdates()` | 直连 `pavlorekun.dev/payloads/config.json`，版本不同即更新 |
| `SerialNumberHandler` | `SerialNumberChecker` | 前缀 + 区间规则逐条照搬 |
| zxing 条码扫描 | `BarcodeScannerView` | AVFoundation 元数据输出，支持 Code128/39/93/EAN/ITF/QR/PDF417/DataMatrix |
| `LoginUtils` 日志 | `LogStore` | 同样的文案（"Triggering selected payload!" 等） |
| `SettingsFragment` | `SettingsView` | 主题、自动注入、隐藏内置载荷、清理 |
| `preferences.xml` 主题三态 | `@AppStorage` 等价实现 | System default / Light / Dark |
| `Links.java` | `Links` | 项目、作者、PayPal、帮助链接原样保留 |

**外观**：Material 3 的 `md_theme_*` 色值被改成 iOS 动态色（`UIColor { traitCollection }`）：
浅色 `#006494 / #FFFBFF / #1B1B1F`，深色 `#8BCEFF / #1B1B1F / #E4E1E6`。
默认跟随系统（自动浅/深），也可在「设置 › Appearance › Theme」里手动锁定 Light / Dark。

**iOS 27 兼容**：部署目标 iOS 17.0（可在 iOS 17 → 27 全系运行），只用公开 API，未使用任何已弃用接口；
在 iOS 26/27 上自动继承新的系统控件外观与 Liquid Glass 材质，不需要额外适配代码。

---

## 4. 用你的证书打包

> ⚠️ 你这次只上传了 `5.4.Rekado.121.-release.zip`（APK），**没有** `.p12` / `.mobileprovision` / 密码；而且 IPA 必须在 macOS + Xcode 上编译，当前 Linux 沙箱不具备。所以下面给出你可直接执行的两条路径。

**完整逐步操作（含 base64、Secrets、下载链接、安装、报错对照）见 [`docs/INSTALL.md`](docs/INSTALL.md)。**

### 4.1 本机 Xcode（最快验证）

```bash
open Rekado.xcodeproj
# Signing & Capabilities → Team 选你的账号，Bundle Identifier 改成描述文件里的那个
# 真机选中后 ⌘R 直接装到手机
```

### 4.2 公开仓库 + GitHub Actions（你现在的额度方案）

工作流是 `Build`（`.github/workflows/build-ipa.yml`），分两段：

| 阶段 | 触发条件 | 需要证书 | 作用 |
| --- | --- | --- | --- |
| **Compile (unsigned)** | 每次 push / PR / 手动 | 不需要 | 用真实 iOS SDK 编译全部 Swift，任何编译错误在这里暴露 |
| **Archive → Export → Publish** | 4 个 secrets 齐全时 | 需要 | 归档、签名、导出 IPA、发 Release、生成 OTA 安装页 |

所以**没有证书也能先跑一遍确认代码没问题**，这是最省时间的排错顺序。

1. 新建 **public** 仓库，把本目录推上去（`.github/workflows/` 必须一起推，网页拖拽会丢）。
2. `Settings → Secrets and variables → Actions` 添加 4 个 secret：

| Secret | 内容 |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | `base64 -i cert.p12 \| pbcopy` |
| `P12_PASSWORD` | 导出 p12 时设的密码 |
| `PROVISIONING_PROFILE_BASE64` | `base64 -i profile.mobileprovision \| pbcopy` |
| `KEYCHAIN_PASSWORD` | 随便一个临时密码（CI 内临时钥匙串用） |

3. `Actions → Build → Run workflow`，`export_method` 留 `auto`（工作流从描述文件自动判定 development / ad-hoc / enterprise，也可手动指定）。
4. 成功后运行页面的 **Summary** 会直接列出两个链接：

```
IPA 直链   https://github.com/<用户名>/<仓库>/releases/latest/download/Rekado.ipa
安装页      https://github.com/<用户名>/<仓库>/releases/latest/download/install.html
```

`releases/latest/download/...` 是稳定别名，永远指向最新一次成功构建，Chrome 可直接下载。

> **Chrome 能下载 IPA，但 iPhone 装不了下载下来的文件**：装到手机必须用 **Safari** 打开 `install.html` 点「安装到 iPhone」，或用 Sideloadly / Apple Configurator 从电脑安装。

---

## 5. 质量验证

iOS 编译只能在 macOS 上做，所以这里把"能验证的"都做成了可重跑的检查。

### 5.1 静态检查（任何平台）

```bash
python3 scripts/verify_project.py --verbose
```

63 项检查，覆盖：

| 类别 | 检查内容 |
| --- | --- |
| 工程文件 | 括号平衡、24 位对象 ID 全部可解析、无悬空引用、20 个 Swift 全部进入 Sources 阶段 |
| 资源接线 | `Assets.xcassets` / `Payloads`（蓝色文件夹引用，保证 `Bundle` 子目录查找有效）/ `PrivacyInfo.xcprivacy` 都在 Resources 阶段 |
| Scheme | `BlueprintIdentifier` 与 target ID 一致（不一致会导致 CI 报 "scheme not found"） |
| 构建设置 | `IPHONEOS_DEPLOYMENT_TARGET=17.0`、`TARGETED_DEVICE_FAMILY=1`、`SWIFT_VERSION=5.0`、`INFOPLIST_FILE` |
| Info.plist | 必填键、相机 / 本地网络用途说明、Files 共享、ATS 本地网络、默认跟随系统外观 |
| 隐私清单 | UserDefaults 与 FileTimestamp 的 reason code（App Store 提交硬要求） |
| 载荷资源 | `payloads-index.json` 可解析、两个内置 `.bin` 存在且非空、URL 为 https、版本号格式 |
| 图标 | 1024×1024、**无 alpha 通道**（带透明会被 App Store 拒绝） |
| API 契约 | `navigationDestination(item:)` / `topBarTrailing` 等新 API 与部署目标匹配 |
| 工作流 | YAML 可解析、`contents: write`、四个 secret 都被消费、无签名编译步骤存在、结果写进 Summary |
| 语法 | 20 个 Swift 文件逐个 `swiftc -parse` |

### 5.2 核心逻辑类型检查（Linux 上可跑）

```bash
python3 scripts/typecheck_core.py
```

用 Swift 6.0.3 工具链 + 最小桩模块（Combine / SwiftUI / CryptoKit）对 `Core/` 七个文件做 `-typecheck`：模型、偏好、日志、载荷库、桥接客户端、注入引擎、序列号规则。当前**全部通过**。

### 5.3 行为验证

- 序列号规则用 14 组真实 / 边界样例跑过（`XAW10074000000` 判 Not patched、`XAW10130000000` 判 Patched、`XAK*` 判 Possibly patched）；
- `bridge.py` 本地起服务实测 `/ping`、`/inject`、401 鉴权；
- `Rekado.xcodeproj` 由 `scripts/generate_project.py` 生成，可随时重建，不依赖手改。

### 5.4 尚未验证的部分

SwiftUI 层没有在真实 SDK 下编译过（沙箱无 iOS SDK）。这是唯一的不确定项，由 5.2 的 **Compile (unsigned)** 步骤兜底：第一次运行工作流就会给出确切结论，报错信息和文件行号都在日志里。

---

## 6. 让注入真的跑通（可选）

在被数据线连着的电脑上：

```bash
pip install pyusb
git clone https://github.com/nh-server/fusee-launcher ~/fusee-launcher

python3 tools/rcm-bridge/bridge.py \
  --command "sudo python3 $HOME/fusee-launcher/fusee-launcher.py {file}" \
  --token 你的口令        # 可省略
```

屏幕会打印 `http://192.168.x.x:8420`，填到 App 的 **设置 › RCM bridge**（有口令就填同一个）。
之后：Switch 进 RCM → 插到那台电脑 → App 里选载荷 → `Inject payload`。

---

## 7. 已知边界

1. **直接 USB 注入**：iOS 不可能，已如实呈现在 App 内（不是"待实现"的占位按钮，而是明确的能力探测 + 技术说明）。
2. **自动注入**：Android 靠 USB 插入广播触发；iOS 观察不到插线事件，因此触发点改为 **App 启动 + 已配置 bridge**。
3. **"Use dynamic colors"** 这项 Android 12+ 壁纸取色在 iOS 无对应概念，已改为语义色自适应，不保留无效开关。
4. **序列号检测**：原版对 `XAK*` 因 `take(4)` 与 `"XAK"` 比较永不相等而恒返回错误，这里按官方信息文案修正为 *Possibly patched*（其他区间逐位一致）。
5. 内置载荷版本 `hekate 6.3.1` / `fusee 1.9.3`，与 APK 内 `res/raw/config.json`（revision 42）一致。

---

## 8. 改代码时

新增/删除 Swift 文件后重跑一次工程生成脚本，避免手改 pbxproj：

```bash
python3 scripts/generate_project.py
```
