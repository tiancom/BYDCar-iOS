# 从 GitHub 构建并安装 Rekado（逐步操作）

这份文档只讲一件事：把你手上的工程变成能装到 iPhone 上的 `.ipa`，并拿到一个**可以直接点开下载的链接**。

先说清两件容易误解的事：

1. **Chrome 能下载 `.ipa`，但 iPhone 装不了下载下来的文件。** iOS 只认两种安装方式：Safari 打开 `itms-services://` 安装页，或用电脑端工具（AltStore / Sideloadly / Xcode）。所以下载链接和安装链接是两个不同的链接。
2. **链接是构建成功后才存在的。** 仓库还不存在，没有任何人（包括我）能提前给出真实 URL。下面第 6 步给出的是**固定格式的稳定链接**，你仓库一建好、第一次构建成功，它就永久有效。

---

## 0. 你会得到的产物

| 产物 | 用途 | 链接形态 |
| --- | --- | --- |
| `Rekado.ipa` | 下载、存档、Sideloadly 安装 | `https://github.com/<用户名>/<仓库>/releases/latest/download/Rekado.ipa` |
| `install.html` | 手机 Safari 一键安装 | `https://github.com/<用户名>/<仓库>/releases/latest/download/install.html` |
| `manifest.plist` | OTA 安装的清单文件 | 自动被 install.html 引用，无需手动打开 |

`releases/latest/...` 是 GitHub 的稳定别名，永远指向最新一次成功发布，不用管第几次构建。

---

## 1. 你需要准备的东西

| 项目 | 说明 |
| --- | --- |
| GitHub 账号 | 公开仓库，Actions 用 macOS runner **完全免费、无分钟数上限** |
| 开发者证书 | `.p12` 文件（**必须包含私钥**），以及导出时设置的密码 |
| 描述文件 | `.mobileprovision`，里面要包含你要安装的那台 iPhone 的 UDID（Ad Hoc / Development 时） |
| 一台电脑 | Windows 或 macOS 都行，只用来上传文件和生成 base64 |

> 你的证书如果是「Apple Distribution」→ 走 Ad Hoc 分发；
> 如果是「Apple Development」→ 只有描述文件里登记过的设备能装，证书 7 天～1 年有效，过期要重新构建。

---

## 2. 创建仓库并上传代码

### 2.1 先建一个空仓库

1. 打开 <https://github.com/new>
2. **Repository name** 填 `rekado-ios`（名字随意，后面链接要对应）
3. 选 **Public**（公开仓库才有免费 macOS runner）
4. 其它都不要勾（不要加 README、不要加 .gitignore）
5. 点 **Create repository**

### 2.2 上传代码（三选一）

> ⚠️ **不要用网页拖拽上传。** 网页上传会丢掉 `.github` 这种以点开头的目录，工作流就没了，后面根本跑不起来。

**方式 A：命令行（最稳，推荐）**

```bash
cd Rekado-iOS
git init -b main
git add -A
git commit -m "Rekado for iOS"
git remote add origin https://github.com/<你的用户名>/rekado-ios.git
git push -u origin main
```

推送时弹窗要账号密码，密码处填 **Personal Access Token**（<https://github.com/settings/tokens> → Generate new token (classic) → 勾 `repo`），不是登录密码。

**方式 B：GitHub Desktop**

`File → Add local repository` 选中 `Rekado-iOS` 文件夹 → 它会提示创建仓库 → `Publish repository` 时**取消勾选 Keep this code private**。

**方式 C：已经会用 git 的话**

```bash
git clone https://github.com/<你的用户名>/<空仓库>.git
# 把 Rekado-iOS 里的内容（含 .github）拷进去
git add -A && git commit -m "init" && git push
```

上传完成后，仓库首页应该能看到这些：`Rekado/`、`Rekado.xcodeproj/`、`.github/`、`scripts/`、`tools/`。

---

## 3. 把证书转成 base64

证书和描述文件都以**文本**形式存进 GitHub Secrets，所以要先转 base64。

**macOS**

```bash
base64 -i cert.p12 | pbcopy
base64 -i profile.mobileprovision | pbcopy
```

（`pbcopy` 直接进剪贴板，两条命令分别执行、分别粘贴到不同的 secret）

**Windows（PowerShell）**

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\你\Desktop\cert.p12")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\你\Desktop\profile.mobileprovision")) | Set-Clipboard
```

**Linux**

```bash
base64 -w0 cert.p12 > cert.b64
```

注意三点：

- 必须是一整行，中间不能有换行或空格（`openssl base64 -A` 或 `-w0` 保证这点）；
- `.p12` 必须**含私钥**，只有证书没有私钥时 CI 会在签名阶段报 `No signing certificate found`；
- 不要把这些内容提交进仓库，只放 Secrets。

---

## 4. 配置 4 个 Secrets

进入仓库 → **Settings** → 左侧 **Secrets and variables** → **Actions** → 右上 **New repository secret**，逐个添加：

| Name（必须一字不差） | Value |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | 第 3 步 `cert.p12` 的 base64 |
| `P12_PASSWORD` | 导出 `.p12` 时设置的密码 |
| `PROVISIONING_PROFILE_BASE64` | 第 3 步 `.mobileprovision` 的 base64 |
| `KEYCHAIN_PASSWORD` | 随便定一个密码（例如 `Rekado2026`），只用于 CI 里的临时钥匙串，不会外传 |

四个都填了，工作流才会进入签名环节；缺一个就只做编译检查，不产出 IPA。

---

## 5. 第一次运行（先做编译检查）

进入仓库 → **Actions** → 左侧 **Build** → 右侧 **Run workflow**：

- Branch 选 `main`
- `export_method` 保持 `auto`（工作流会从描述文件自动判断是 development / ad-hoc / enterprise）
- 点绿色 **Run workflow**

接着点进这次运行，会依次看到这些步骤：

| 步骤 | 作用 | 失败说明 |
| --- | --- | --- |
| Select newest Xcode | 选 runner 上最新 Xcode，打印版本 | 基本不会失败 |
| Validate project file | `xcodebuild -list` + `plutil -lint` | 工程文件或 plist 语法错 |
| **Compile (unsigned)** | 用真实 iOS SDK 编译整个 App，**不需要证书** | Swift 编译错误会在这里暴露 |
| Detect signing assets | 检查 secrets 是否齐全 | 缺 secret 会跳到 Summary 提示 |
| Install signing assets | 导入 p12 / 描述文件，自动识别证书名与导出方式 | 证书/密码/描述文件问题 |
| Archive / Export IPA | 归档并导出签名 IPA | 签名配置问题 |
| Publish release | 建 Release、挂 IPA、生成安装页 | 权限问题（已预设 contents: write） |

**建议：第一次先不加 secrets 跑一遍。** 编译通过说明工程本身没问题，再补 secrets 跑第二次，失败就只可能是签名，排查范围小很多。

一次构建大约 6～12 分钟（公开仓库排队情况而定）。

---

## 6. 拿下载链接

构建成功后，有两个地方能看到链接：

**① 运行页面的 Summary（最方便）**

Actions → 点进这次运行 → 页面底部 **Summary**，会有一张表：

```
| 用途                                 | 链接 |
| IPA 直链（电脑 / Chrome 下载）        | https://github.com/你/rekado-ios/releases/download/build-7/Rekado.ipa |
| 安装页（必须在 iPhone Safari 打开）   | https://github.com/你/rekado-ios/releases/download/build-7/install.html |
```

**② Releases 页面**

仓库首页右侧 **Releases**，每次构建生成一个 `build-<编号>` 的 Release，附件里就是这三个文件。

**③ 稳定链接（推荐收藏，永远指向最新成功构建）**

把 `<用户名>`、`<仓库>` 换成你自己的：

```
https://github.com/<用户名>/<仓库>/releases/latest/download/Rekado.ipa
https://github.com/<用户名>/<仓库>/releases/latest/download/install.html
```

这个链接是公开仓库的直链，Chrome、Edge、IDM、迅雷都能直接下载，不需要登录 GitHub。

---

## 7. 装到 iPhone 上

**电脑下载（Chrome 可以）**

打开 IPA 直链就能下载，用来存档或用 Sideloadly 装机。

**手机安装（必须 Safari）**

1. iPhone 上用 **Safari** 打开 `install.html`
2. 点蓝色按钮「安装到 iPhone」
3. 弹窗点「安装」→ 回到桌面，图标变灰并显示进度
4. 装完如果打不开，去 **设置 → 通用 → VPN 与设备管理**，找到你的开发者证书，点「信任」

Chrome / Edge / 微信内置浏览器**不能**触发 `itms-services`，这是系统限制，不是链接坏了。

---

## 8. 常见失败与处理

| 报错 / 现象 | 原因 | 处理 |
| --- | --- | --- |
| `No signing certificate "iOS Distribution" found` | p12 里没私钥，或密码错 | 在钥匙串里重新导出 p12（选中证书+私钥），确认密码 |
| `Provisioning profile "..." doesn't include signing certificate` | 描述文件与这张证书不是一对 | 在 Apple Developer 后台重新生成描述文件 |
| `The bundle identifier ... does not match the provisioning profile` | App ID 与 bundle id 不一致 | 工作流已自动采用描述文件里的 App ID；若仍报错，说明描述文件是通配符 `*`，改成显式 App ID |
| `Unable to install ... This app cannot be installed because its integrity could not be verified` | 设备 UDID 不在描述文件里，或证书被吊销 | Ad Hoc 描述文件里补 UDID，重新构建 |
| 安装完成但点开闪退 | 描述文件过期 / 未信任证书 | 设置里信任证书；过期就重新构建 |
| 构建 45 分钟超时 | runner 排队或卡在签名 | 重跑；连续失败看 Archive 日志最后 100 行 |
| Summary 里只有「编译检查已通过」 | secrets 缺失或名字拼错 | 核对第 4 步四个名字，大小写敏感 |
| `xcodebuild: error: ... requires a provisioning profile` | 描述文件没被正确安装 | 检查 `PROVISIONING_PROFILE_BASE64` 是否为完整文件内容 |

失败时这次运行的日志尾部 40 行会自动存成 `compile-log-<编号>` 附件，可以直接下载发我。

---

## 9. 关于 iOS 27 / 新 SDK

- 工程的部署目标是 **iOS 17.0**，iOS 17 ~ iOS 27 全都能装、能跑。
- 构建用的是 runner 上**最新可用的 Xcode**（步骤 1 会自动 `xcode-select` 到最新版本），所以会自然继承 iOS 26/27 的系统控件外观。
- 如果 runner 的 Xcode 比你手机的 iOS 版本旧也没关系：App 用旧 SDK 编译，仍可在新系统上运行，只是用不上新系统的专属视觉细节。

---

## 10. 我这边还能帮你省掉哪些步骤

把下面任意一项告我，我直接改进工程，你不用再手动对：

- 描述文件里的 **App ID** 和 **Team ID** → 我把默认 Bundle ID 改成一致，签名就不会再有分歧；
- 证书类型（Apple Distribution / Apple Development）→ 我把默认 `export_method` 固定，不用每次选；
- 想要中文界面 → 我加 `zh-Hans` 本地化（现在只有英文，和原版 APK 的默认文案一致）。
