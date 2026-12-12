/* BYD 控车 iOS 桥接垫片
 * 原版 app.js 通过 window.AndroidBridge.<方法>(...) 同步调用原生并立即取返回值，
 * WKWebView 没有同步桥，这里用 window.prompt 的同步语义把调用转给 Swift。
 * Swift 侧在 WKUIDelegate 的 runJavaScriptTextInputPanelWithPrompt 里拦截。
 */
(function () {
  'use strict';
  if (window.__qinlBridgeInstalled) return;
  window.__qinlBridgeInstalled = true;

  var SEQ = '__QINL_BRIDGE__';
  var CALL = function (name, args) {
    var payload;
    try {
      payload = JSON.stringify({ n: name, a: args || [] });
    } catch (e) {
      payload = JSON.stringify({ n: name, a: [] });
    }
    var out = null;
    try {
      out = window.prompt(SEQ, payload);
    } catch (e) {
      out = null;
    }
    return out === null || out === undefined ? '' : out;
  };

  var names = [
    'a11yState','accountKeyPrepare','advParams','advSet','alarmAck','alarmState',
    'autoStartSteps','batteryIgnored','bcnReadName','bgScenes','bgScenesSet',
    'bgStopStat','bleLock','bleState','bleUnlock','cardCfg','chargeBookingGet',
    'chargeBookingPref','chargeBookingSet','chargeNotif','chargePause',
    'checkUpdateNow','cloudLoginState','cmd','cmdLog','cmdLogClear','confAllFiles',
    'confBackupNow','confBakState','config','confRestoreNow','copyText',
    'delBtnSound','docs','energy','exportDiag','getCarName','gps','haptic',
    'hasBlePerm','hideRecents','iconList','iconPick','iconPin','iconSet',
    'ignoreUpdate','incarCfg','incarPick','incarScan','incarStatus',
    'isHuaweiLike','jsLog','keepAliveReport',    'keeperStart','keeperStop','loginFlow','legacyPrepare',
    'logoutAccount','notifDiag','openA11y','openAutoStart','openConfAllFiles',
    'openKeepAliveFix','openMap','openMapApp','openNotifChannel','openSubTest',
    'openUpdateUrl','ownerPhonePending','permState','pickImage','pickSound',
    'playBtnSound','playBuiltinSound','playDefaultSound','pocketState',
    'prepDelete','prepList','prepManualGet','prepManualSave','prepSave','putLsSnapshot',
    'refreshDocs','removeBtAuth','requestBattery','requestBlePerm','requestPerm',
    'runtimeState','saveAssetImage','saveConfig','scopeHistory','scopeHistorySince',
    'seatVerify','setAirPreset','setAutoFar','setAutoNear','setBarBle',
    'setBars','setBatteryIgnored','setBrakeStart','setBtnSoundVol','setCabinGuard',
    'setCarName','setChargePause','setDoorStart','setDoorStartCmd','setDoorStartSource',
    'setEngineGuard','setFastConnect','setHideRecents','setLegacyPhone','setLockGap',
    'setLockOrder','setLockSteps','setLowScan','setRssiEnter','setRssiExit',
    'setSoundEnabled','setTempAwayNotify','setUnlockStart','setWifiRelock',
    'setPureCloud','setPureCloudNear','setPureCloudFar','signNow','signSetAuto',
    'signState','sndLoad','sndStore','status','statusFresh','statusResume',
    'sysDark','takeLocalRestore','tempAwayNotifyState','tripStore','tripStorePut',
    'version','watchHasSession','watchKeyRefresh','watchQrCancel','watchQrStart',
    'wifiCandidates','setBleState','openUrl','setCardCfg','setIncarCfg',
    'setBleWatchPhone','setChargeNotif','setBgWifi','setBgWifiRssi','setBgSched',
    'setSeason','setVibration','setVolume','getSeason','getVolume','getVibration'
  ];

  var bridge = {};
  for (var i = 0; i < names.length; i++) {
    (function (n) {
      bridge[n] = function () {
        return CALL(n, Array.prototype.slice.call(arguments));
      };
    })(names[i]);
  }
  window.AndroidBridge = bridge;
})();
