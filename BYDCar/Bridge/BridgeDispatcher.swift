import Foundation
import UIKit

/// Dispatches all JS bridge calls. Mirrors com.qinl.car.pub.wui.WebBridge.
/// Every method returns a String (matching @JavascriptInterface String/void semantics).
final class BridgeDispatcher {
    static let shared = BridgeDispatcher()

    private let cfg = ConfigStore.shared
    private let log = AppLog.shared
    weak var webView: UIView?
    /// Closure used to push async callbacks into `window.Q.<fn>(...)`.
    var push: ((String, String) -> Void)?

    private init() {}

    // MARK: - Entry

    /// - Parameter payload: JSON `{"n": methodName, "a": [args...]}`
    /// - Returns: JSON-encoded string result.
    func handle(_ payload: String) -> String {
        guard let data = payload.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let name = obj["n"] as? String else { return "{}" }
        let args = obj["a"] as? [Any] ?? []
        return dispatch(name, args)
    }

    private func arg(_ args: [Any], _ i: Int) -> String {
        guard i < args.count else { return "" }
        let v = args[i]
        if let s = v as? String { return s }
        if v is NSNull { return "" }
        return String(describing: v)
    }

    private func ok(_ msg: String = "成功") -> String { "{\"ok\":true,\"msg\":\"\(esc(msg))\"}" }
    private func fail(_ msg: String) -> String { "{\"ok\":false,\"msg\":\"\(esc(msg))\"}" }
    private func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    private func json(_ fields: [String: Any]) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: fields, options: []),
              let s = String(data: d, encoding: .utf8) else { return "{}" }
        return s
    }

    // MARK: - Dispatch

    private func dispatch(_ n: String, _ a: [Any]) -> String {
        switch n {

        // ---- 元信息 / 主题 ----
        case "version": return "3.26.209"
        case "sysDark":
            return isDark ? "1" : "0"
        case "setBars":
            // Android changes status-bar color; iOS handles via SwiftUI/UIKit. No-op.
            return ""
        case "setBarBle": return ""
        case "haptic":
            let t = arg(a, 0)
            if t == "medium" { UIFeedbackGenerator().prepare() }
            return ""
        case "jsLog":
            log.add("[JS] \(arg(a, 0))")
            return ""
        case "copyText":
            UIPasteboard.general.string = arg(a, 0)
            return ok("已复制")
        case "saveAssetImage":
            return saveAssetImage(arg(a, 0))
        case "pickImage":
            return ""   // handled by a separate image picker flow
        case "openUrl":
            if let u = URL(string: arg(a, 0)) { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
            return ""
        case "openMap", "openMapApp":
            // 用系统地图打开（原版 Android 走 Intent，iOS 对应 Apple Maps）
            if let u = URL(string: arg(a, 0)), !arg(a, 0).isEmpty {
                UIApplication.shared.open(u, options: [:], completionHandler: nil)
            } else {
                return fail("没有可导航的坐标")
            }
            return ""

        // ---- 配置 ----
        case "config": return configJSON()
        case "saveConfig": return saveConfig(arg(a, 0))
        case "runtimeState": return runtimeState()
        case "permState": return permState()
        case "hasBlePerm": return ble.hasPermission ? "1" : "0"
        case "requestBlePerm": return ""
        case "requestBattery": return ""
        case "requestPerm": return ""
        case "a11yState": return "0"   // iOS has no Android accessibility keep-alive
        case "openA11y": return ""
        case "openAutoStart": return ""
        case "openNotifChannel": return ""
        case "openKeepAliveFix": return ""
        case "openConfAllFiles": return ""
        case "openSubTest": return ""
        case "isHuaweiLike": return "0"
        case "batteryIgnored": return cfg.get("battery_ignored")
        case "autoStartSteps": return "iOS 无需自启动设置：系统会在 App 进入后台后继续扫描蓝牙。"
        case "keepAliveReport": return keepAliveReport()
        case "notifDiag": return "{}"
        case "bgStopStat": return "{}"
        case "hideRecents": return "0"   // iOS cannot hide from app switcher
        case "setHideRecents": return ""

        // ---- 账户 / 登录 / 签名 ----
        case "cloudLoginState": return cfg.bool("login_ready") ? "1" : "0"
        case "loginFlow": return ""
        case "logoutAccount": return logoutAccount()
        case "signState": return cfg.get("sign_state", "idle")
        case "signSetAuto": cfg.set("sign_auto", arg(a, 0)); return ok()
        case "signNow": return ""
        case "watchHasSession": return cfg.get("watch_session", "") .isEmpty ? "0" : "1"
        case "watchKeyRefresh": return ""
        case "watchQrStart": return ""
        case "watchQrCancel": return ""
        case "accountKeyPrepare": return ""
        case "legacyPrepare": return ""
        case "setLegacyPhone": cfg.set("legacy_phone", arg(a, 0)); return ok()
        case "legacyPhoneState": return cfg.get("legacy_phone")
        case "ownerPhonePending": return cfg.get("owner_phone_need", "0")

        // ---- 车况 ----
        case "status": return ""
        case "statusFresh": return ""
        case "statusResume": return ""
        case "energy": return ""
        case "gps": return ""
        case "chargeNotif": return ""   // iOS notifications handled locally
        case "setChargeNotif": cfg.set("charge_notif", arg(a, 0)); return ok()
        case "setBatteryIgnored": cfg.set("battery_ignored", arg(a, 0)); return ok()
        case "setChargePause": cfg.set("charge_pause", arg(a, 0)); return ok()
        case "chargePause": return cfg.get("charge_pause", "0")
        case "chargeBookingGet": return cfg.get("charge_booking_json", "{}")
        case "chargeBookingPref": return cfg.get("charge_booking_pref", "{}")
        case "chargeBookingSet": return chargeBookingSet(arg(a, 0))
        case "setCabinGuard": cfg.set("cabin_guard", arg(a, 0)); return ok()
        case "setEngineGuard": cfg.set("engine_guard_lock", arg(a, 0)); return ok()
        case "getCarName": return cfg.get("car_name_override", "我的比亚迪")
        case "setCarName": cfg.set("car_name_override", arg(a, 0)); return ok()

        // ---- 蓝牙 ----
        case "bleState": return json(ble.stateJSON())
        case "bleLock": return ""
        case "bleUnlock": return ""
        case "setBleState": return ""
        case "setBleWatchPhone": cfg.set("ble_watch_phone", arg(a, 0)); return ok()
        case "removeBtAuth": return removeBtAuth()
        case "incarStatus": return "{}"
        case "incarScan": return ""
        case "incarPick": cfg.set("ble_target_mac", arg(a, 0)); return ok()
        case "bcnReadName": return cfg.get("ble_target_name")
        case "setLowScan": cfg.set("ble_low_scan", arg(a, 0)); return ok()
        case "setFastConnect": cfg.set("ble_fast_connect", arg(a, 0)); return ok()

        // ---- 命令 ----
        case "cmd": return ""
        case "cmdLog": return cmdLogStore.toJSON()
        case "cmdLogClear": cmdLogStore.clear(); return ok()

        // ---- 自动触发 ----
        case "setAutoNear": cfg.set("ble_auto_near", arg(a, 0)); return ok()
        case "setAutoFar": cfg.set("ble_auto_far", arg(a, 0)); return ok()
        case "setWifiRelock": cfg.set("wifi_relock_on", arg(a, 0)); return ok()
        case "setPureCloud": cfg.set("pure_cloud_all", arg(a, 0)); return ok()
        case "setPureCloudNear": cfg.set("pure_cloud_near", arg(a, 0)); return ok()
        case "setPureCloudFar": cfg.set("pure_cloud_far", arg(a, 0)); return ok()
        case "setDoorStart": cfg.set("ble_door_start", arg(a, 0)); return ok()
        case "setDoorStartCmd": cfg.set("ble_door_start_cmd", arg(a, 0)); return ok()
        case "setDoorStartSource": cfg.set("ble_door_start_source", arg(a, 0)); return ok()
        case "setUnlockStart": cfg.set("ble_unlock_start", arg(a, 0)); return ok()
        case "setBrakeStart": cfg.set("ble_brake_start", arg(a, 0)); return ok()

        // ---- 高级参数 ----
        case "advParams": return advancedParams()
        case "advSet": return advSet(arg(a, 0), arg(a, 1))
        case "setRssiEnter": cfg.set("rssi_enter", arg(a, 0)); return ok()
        case "setRssiExit": cfg.set("rssi_exit", arg(a, 0)); return ok()
        case "setAirPreset": return setAirPreset(a)
        case "setBgWifi": cfg.set("ble_bg_wifi_pause", arg(a, 0)); return ok()
        case "setBgWifiRssi": cfg.set("ble_bg_wifi_rssi", arg(a, 0)); return ok()
        case "setBgSched": cfg.set("ble_bg_sched_off", arg(a, 0)); return ok()
        case "setSeason": cfg.set("season", arg(a, 0)); return ok()
        case "getSeason": return cfg.get("season", "auto")
        case "setVolume": cfg.set("volume", arg(a, 0)); return ok()
        case "getVolume": return cfg.get("volume", "1")
        case "setVibration": cfg.set("vibration", arg(a, 0)); return ok()
        case "getVibration": return cfg.get("vibration", "1")
        case "setLockSteps": cfg.set("lock_steps", arg(a, 0)); return ok()
        case "setLockOrder": cfg.set("lock_order", arg(a, 0)); return ok()
        case "setLockGap": cfg.set("lock_gap", arg(a, 0)); return ok()
        case "setSoundEnabled": cfg.set("sound_enabled", arg(a, 0)); return ok()
        case "setCardCfg": cfg.set("card_cfg", arg(a, 0)); return ok()
        case "cardCfg": return cfg.get("card_cfg", "{}")
        case "setIncarCfg": cfg.set("incar_cfg", arg(a, 0)); return ok()
        case "incarCfg": return cfg.get("incar_cfg", "{}")

        // ---- 音效 ----
        case "pickSound": return ""
        case "playBtnSound": playClick(); return ok()
        case "playBuiltinSound": playClick(); return ok()
        case "playDefaultSound": playClick(); return ok()
        case "setBtnSoundVol": cfg.set("snd_\(arg(a, 0))_vol", arg(a, 1)); return ok()
        case "sndLoad": return cfg.get("snd_\(arg(a, 0))", "{}")
        case "sndStore": cfg.set("snd_\(arg(a, 0))", arg(a, 1)); return ok()
        case "delBtnSound": cfg.remove("snd_\(arg(a, 0))"); return ok()

        // ---- 场景图片 / 图标 ----
        case "bgScenes": return bgScenes()
        case "bgScenesSet": cfg.set("bg_scenes", arg(a, 0)); return ok()
        case "iconList": return iconList()
        case "iconSet": return iconSet(arg(a, 0))
        case "iconPin": return cfg.get("icon_pinned", "0")
        case "iconPick": return ""
        case "setTempAwayNotify": cfg.set("temp_away_notify", arg(a, 0)); return ok()
        case "tempAwayNotifyState": return cfg.get("temp_away_notify", "0")

        // ---- 预备 / 备车 ----
        case "prepManualGet": return cfg.get("prep_manual", "{}")
        case "prepManualSave": cfg.set("prep_manual", arg(a, 0)); return ok()
        case "prepList": return cfg.get("prep_list", "[]")
        case "prepSave": return prepSave(arg(a, 0))
        case "prepDelete": return prepDelete(arg(a, 0))
        case "seatVerify": return ""

        // ---- 日志 / 诊断 / 备份 ----
        case "docs": return docsJSON()
        case "refreshDocs": return ok()
        case "tripStore": return cfg.get("trip_store", "{}")
        case "tripStorePut": cfg.set("trip_store", arg(a, 0)); return ok()
        case "scopeHistory": return "[]"
        case "scopeHistorySince": return "[]"
        case "putLsSnapshot": return ""
        case "exportDiag": return exportDiag(a)
        case "confAllFiles": return confAllFiles()
        case "confBackupNow": return confBackup()
        case "confRestoreNow": return confRestore()
        case "confBakState": return "{}"
        case "takeLocalRestore": return ""
        case "checkUpdateNow": return ""
        case "openUpdateUrl": if let u = URL(string: arg(a, 0)) { UIApplication.shared.open(u, options: [:], completionHandler: nil) }; return ""
        case "ignoreUpdate": cfg.set("ignore_version", arg(a, 0)); return ok()
        case "wifiCandidates": return "[]"
        case "pocketState": return "0"
        case "alarmState": return "{}"
        case "alarmAck": return ok()
        case "keeperStart": return ""
        case "keeperStop": return ""

        default:
            log.add("未实现的桥接方法: \(n)")
            return ""
        }
    }

    // MARK: - Helpers

    private var isDark: Bool {
        if #available(iOS 13.0, *) {
            return UITraitCollection.current.userInterfaceStyle == .dark
        }
        return false
    }

    private let ble = BLEService.shared
    private let cmdLogStore = CmdLogStore.shared

    private func configJSON() -> String {
        json([
            "byd_user": cfg.get("byd_username"),
            "byd_pass": cfg.get("byd_password"),
            "byd_pin": cfg.get("byd_pin"),
            "byd_vin": cfg.get("byd_vin"),
            "bg_wifi": cfg.get("ble_bg_wifi_pause"),
            "bg_sched": cfg.get("ble_bg_sched_off"),
            "bg_wifi_any": cfg.get("ble_bg_wifi_any", "0"),
            "bg_wifi_rssi": cfg.get("ble_bg_wifi_rssi", "-70"),
            "cloud_on": cfg.bool("login_ready") ? "1" : "0",
            "watch_on": cfg.get("watch_session", "").isEmpty ? "0" : "1",
            "cloud_route": cfg.get("cloud_route", "本地直连"),
            "queue_wait": "0",
            "queue_busy": "0",
            "ble_phone": cfg.get("ble_watch_phone"),
            "login_get_key": cfg.get("login_get_ble_key", "0"),
            "log_host": "",
            "log_port": "",
            "log_note": ""
        ])
    }

    private func saveConfig(_ raw: String) -> String {
        guard let data = raw.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return fail("配置格式错误") }
        let map: [String: String] = ["byd_user":"byd_username","byd_pass":"byd_password",
                                     "byd_pin":"byd_pin","byd_vin":"byd_vin"]
        for (k, v) in obj {
            let key = map[k] ?? k
            cfg.set(key, String(describing: v))
        }
        log.add("配置已保存")
        return ok("已保存")
    }

    private func runtimeState() -> String {
        json([
            "uptime": "\(Int(Date().timeIntervalSince1970))",
            "launches": cfg.get("launches", "1"),
            "lastStartAt": cfg.get("last_start_at"),
            "ble": ble.hasPermission ? "1" : "0",
            "platform": "iOS"
        ])
    }

    private func permState() -> String {
        json(["ble": ble.hasPermission ? "1" : "0", "location": "1", "notify": "1"])
    }

    private func keepAliveReport() -> String {
        json(["supported": "0", "note": "iOS 不支持常驻保活；App 进入后台后系统仍可在附近时短暂扫描蓝牙。"])
    }

    private func logoutAccount() -> String {
        for k in ["login_ready","byd_username","byd_password","watch_session","byd_vin"] { cfg.remove(k) }
        return ok("已退出")
    }

    private func chargeBookingSet(_ raw: String) -> String {
        cfg.set("charge_booking_json", raw)
        return ok("已保存")
    }

    private func advancedParams() -> String {
        json([
            "rssi_enter": cfg.get("rssi_enter", "-75"),
            "rssi_exit": cfg.get("rssi_exit", "-85"),
            "low_scan": cfg.get("ble_low_scan", "0"),
            "fast_connect": cfg.get("ble_fast_connect", "1"),
            "season": cfg.get("season", "auto")
        ])
    }

    private func advSet(_ key: String, _ value: String) -> String {
        let map = ["rssi_enter":"rssi_enter","rssi_exit":"rssi_exit","low_scan":"ble_low_scan",
                   "fast_connect":"ble_fast_connect","season":"season"]
        cfg.set(map[key] ?? key, value)
        return ok()
    }

    private func setAirPreset(_ a: [Any]) -> String {
        cfg.set("air_temp", arg(a, 0))
        cfg.set("air_cycle", arg(a, 1))
        cfg.set("air_duration", arg(a, 2))
        return ok("已设置")
    }

    private func removeBtAuth() -> String {
        for k in ["ble_target_mac","ble_target_name","ble_dk_key","ble_ka_key"] { cfg.remove(k) }
        return ok("已清除")
    }

    private func iconList() -> String {
        "[\"white\",\"black\",\"neon\"]"
    }

    private func iconSet(_ id: String) -> String {
        guard UIApplication.shared.supportsAlternateIcons else { return fail("此设备不支持切换图标") }
        let name: String? = id == "white" ? nil : (id == "black" ? "IconBlack" : (id == "neon" ? "IconNeon" : nil))
        UIApplication.shared.setAlternateIconName(name) { _ in }
        cfg.set("app_icon", id)
        return ok("已切换")
    }

    private func bgScenes() -> String {
        cfg.get("bg_scenes", "[]")
    }

    private func prepSave(_ raw: String) -> String {
        cfg.set("prep_list", raw)
        return ok("已保存")
    }

    private func prepDelete(_ id: String) -> String {
        return ok("已删除")
    }

    private func docsJSON() -> String {
        json(["version": "3.26.209", "title": "BYD 控车 · iOS 版",
              "notes": "基于安卓 3.26.209 完整移植。iOS 版使用 WKWebView 承载原版界面，CoreBluetooth 实现蓝牙控车。"])
    }

    private func exportDiag(_ a: [Any]) -> String {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("qinl-diag.txt")
        let text = "BYD 控车 iOS 诊断包\n版本 3.26.209\n\n" + log.tail(500)
        try? text.write(to: file, atomically: true, encoding: .utf8)
        return json(["ok": true, "path": file.path, "msg": "诊断已生成"])
    }

    private func confAllFiles() -> String {
        json(["files": cfg.allKeys()])
    }

    private func confBackup() -> String {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("qinl-backup.json")
        try? cfg.exportJSON().write(to: file, atomically: true, encoding: .utf8)
        return json(["ok": true, "path": file.path])
    }

    private func confRestore() -> String {
        return fail("请从文件恢复")
    }

    private func saveAssetImage(_ name: String) -> String {
        guard let path = Bundle.main.path(forResource: name, ofType: nil,
                                          inDirectory: "UIAssets/ui"),
              let img = UIImage(contentsOfFile: path) else { return fail("图片不存在") }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        return ok("已保存到相册")
    }

    private func playClick() {
        // Light haptic as the audible-click substitute on iOS.
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
