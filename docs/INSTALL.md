# BYD 控车 iOS · GitHub 打包安装指南

全程约 25 分钟，Windows / macOS 电脑 + 浏览器即可。公开仓库跑 macOS runner **完全免费、不限分钟**。

## 第 0 步：准备好签名三件套

| 文件 | 说明 |
| --- | --- |
| `证书.p12` | 必须**含私钥**，否则签名失败 |
| `描述文件.mobileprovision` | 与证书配套，Ad Hoc 需含你 iPhone 的 UDID |
| p12 密码 | 导出时你自己设的密码 |

## 第 1 步：建 public 仓库

1. 打开 <https://github.com/new>
2. Repository name 填 `byd-car-ios`
3. 选 **Public**
4. **三个勾全部不要勾**（README / .gitignore / license）
5. 点 **Create repository**

## 第 2 步：上传代码

**推荐 GitHub Desktop（不碰命令行）**：
1. 安装 <https://desktop.github.com> 并登录
2. 解压源码包到 `D:\byd-car-ios`
3. File → Add local repository → 选该文件夹 → create repository
4. 右上角 **Publish repository** → **取消勾选 Keep this code private** → Publish

**或命令行**：
```bash
cd byd-car-ios
git init -b main
git add -A
git commit -m "BYD Car iOS"
git remote add origin https://github.com/你的用户名/byd-car-ios.git
git push -u origin main
```
推送要密码时用 Personal Access Token（<https://github.com/settings/tokens> → Generate new token (classic) → 勾 `repo`），不是登录密码。

> ❌ **绝不要用网页拖拽上传**：会丢掉 `.github` 目录，工作流直接消失。

## 第 3 步：确认工作流传上去了

仓库首页进 `.github` → `workflows`，应看到 `build-ipa.yml`。看不到就回第 2 步重传。

## 第 4 步：转 base64

**Windows**（证书文件夹里 Shift+右键 → 在此处打开 PowerShell）：
```powershell
$b = [Convert]::ToBase64String([IO.File]::ReadAllBytes(".\证书.p12"))
Set-Clipboard -Value $b
"长度: $($b.Length) / 剪贴板: $((Get-Clipboard -Raw).Length)"
```
两个数字相同才粘贴。描述文件同理再来一次。

**macOS**（终端）：
```bash
cd ~/Desktop/签名文件夹
base64 -i 证书.p12 | tr -d '\n' | pbcopy
base64 -i 描述文件.mobileprovision | tr -d '\n' | pbcopy
```

## 第 5 步：填 4 个 Secrets

仓库 → **Settings** → 左侧 **Secrets and variables** → **Actions** → **New repository secret**，加 4 条（名字一字不差、区分大小写）：

| Name | 内容 |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | p12 的 base64 |
| `P12_PASSWORD` | p12 密码（明文，不要 base64） |
| `PROVISIONING_PROFILE_BASE64` | 描述文件的 base64 |
| `KEYCHAIN_PASSWORD` | 随便定，如 `Rekado2026`（明文） |

## 第 6 步：跑构建

Actions → 左侧 **Build** → 右侧 **Run workflow** → Branch 选 `main`，`export_method` 保持 `auto` → 绿色 **Run workflow**。

步骤约 12 步，8~15 分钟：
```
Select newest Xcode        ✓
Validate project file      ✓
Detect signing assets      ✓
Install signing assets     ✓  ← 打印 Identity/Profile/Bundle ID/Method 四行
Archive                    ✓
Export IPA                 ✓
Build OTA manifest         ✓
Upload IPA / Publish       ✓
```

- `Install signing assets` **红了** → p12 没私钥或密码错
- `Archive` **红了** → 证书和描述文件不是一对
- 编译就红 → 把第一条 `error:` 发我

## 第 7 步：拿链接装手机

运行页最底部 **Summary** 里有两条：

```
安装页（iPhone Safari 打开）
https://github.com/你的用户名/byd-car-ios/releases/latest/download/install.html

IPA 直链（电脑下载）
https://github.com/你的用户名/byd-car-ios/releases/latest/download/BYDCar.ipa
```

iPhone 上用 **Safari**（不能用 Chrome / 微信）打开安装页 → 点「安装到 iPhone」→ 回桌面等图标转圈。首次打开若提示"未受信任的开发者"：设置 → 通用 → VPN 与设备管理 → 点你的证书 → 信任。

> 注意：若描述文件是 Ad Hoc，**只有登记过 UDID 的那台 iPhone 能装**。设备不在里面会提示"无法验证 App 的完整性"。

## 卡住时自查

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| Actions 里没有 Build | `.github` 没传上去 | 回第 3 步 |
| Summary 只有"编译检查已通过" | 4 个 secret 缺一个 | 回第 5 步 |
| `No code signing identity found` | p12 没私钥 | 钥匙串里同时选证书+私钥重新导出 |
| `invalid password` | P12_PASSWORD 错 | 重新填密码 |
| `doesn't include signing certificate` | 证书描述文件不匹配 | 后台重新生成描述文件 |
| Safari 点安装没反应 | 用了 Chrome / 微信 | 复制到 Safari 打开 |
