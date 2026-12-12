import Foundation
import UIKit
import CoreBluetooth

/// CoreBluetooth implementation of the BYD BLE link.
/// Service:  42594420-4155-544F-E0A9-E50E24DCCA9E
/// Send:     42590002-4155-544F-E0A9-E50E24DCCA9E (write)
/// Recv:     42590003-4155-544F-E0A9-E50E24DCCA9E (notify)
/// New 16-bit service: 0x3008
final class BLEService: NSObject {
    static let shared = BLEService()

    private(set) var hasPermission: Bool = false
    private(set) var isConnected: Bool = false
    private(set) var lastRssi: Int = 0
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var notifyChar: CBCharacteristic?
    private var seq: Int = 0

    private let serviceUUID = CBUUID(string: "42594420-4155-544F-E0A9-E50E24DCCA9E")
    private let sendUUID    = CBUUID(string: "42590002-4155-544F-E0A9-E50E24DCCA9E")
    private let recvUUID    = CBUUID(string: "42590003-4155-544F-E0A9-E50E24DCCA9E")
    private let newService  = CBUUID(string: "00003008-427D-EE7D-6974-7DC1FA381C07")

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func stateJSON() -> [String: Any] {
        let state: String
        switch central.state {
        case .poweredOn: state = "on"
        case .poweredOff: state = "off"
        case .unauthorized: state = "unauthorized"
        default: state = "unknown"
        }
        return [
            "ok": isConnected,
            "state": state,
            "connected": isConnected ? "1" : "0",
            "rssi": lastRssi,
            "name": ConfigStore.shared.get("ble_target_name"),
            "mac": ConfigStore.shared.get("ble_target_mac")
        ]
    }

    func scan() {
        guard central.state == .poweredOn else { return }
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() { central.stopScan() }

    func connect(name: String) {
        guard let p = peripherals.first(where: { ($0.name ?? "").contains(name) }) else { return }
        connect(p)
    }

    private var peripherals: [CBPeripheral] = []

    private func connect(_ p: CBPeripheral) {
        peripheral = p
        p.delegate = self
        central.connect(p, options: nil)
    }

    /// Sends a legacy control frame. Returns true if a writable characteristic exists.
    @discardableResult
    func sendLegacy(action: String, uid: String, pwd: [UInt8]) -> Bool {
        guard let code = ControlCode.forAction(action), let p = peripheral, let w = writeChar else { return false }
        seq = (seq + 1) & 0xFFFF
        let frame = LegacyFrames.ctrlFrame(cmd: code, seq: seq, uid11: uid, pwd14: pwd)
        p.writeValue(Data(frame), for: w, type: .withResponse)
        return true
    }
}

// MARK: - CBCentralManagerDelegate
extension BLEService: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        hasPermission = central.state != .unauthorized
        if central.state == .poweredOn { scan() }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        lastRssi = RSSI.intValue
        if !peripherals.contains(peripheral) { peripherals.append(peripheral) }
        let name = peripheral.name ?? ""
        // BYD cars advertise the service UUIDs above or a BYD-ish name.
        let uuids = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        let isByd = uuids.contains(serviceUUID) || uuids.contains(newService) ||
                    name.uppercased().contains("BYD") ||
                    ["秦","汉","宋","唐","元"].contains(where: { name.contains($0) })
        if isByd {
            ConfigStore.shared.set("ble_target_name", name)
            ConfigStore.shared.set("ble_target_mac", peripheral.identifier.uuidString)
            BridgeDispatcher.shared.push?("onBleState", "{\"ok\":true,\"name\":\"\(name)\",\"found\":1}")
            connect(peripheral)
            central.stopScan()
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        peripheral.discoverServices([serviceUUID, newService])
        BridgeDispatcher.shared.push?("onBleState", "{\"ok\":true,\"connected\":1}")
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        isConnected = false
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        // Auto-reconnect when app is active
        if UIApplication.shared.applicationState == .active {
            central.connect(peripheral, options: nil)
        }
    }
}

// MARK: - CBPeripheralDelegate
extension BLEService: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for s in services {
            peripheral.discoverCharacteristics([sendUUID, recvUUID], for: s)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let chars = service.characteristics else { return }
        for c in chars {
            if c.uuid == sendUUID { writeChar = c }
            if c.uuid == recvUUID {
                notifyChar = c
                peripheral.setNotifyValue(true, for: c)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let hex = LegacyFrames.hexOf([UInt8](data))
        BridgeDispatcher.shared.push?("onBle", "{\"ok\":true,\"hex\":\"\(hex)\"}")
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        lastRssi = RSSI.intValue
    }
}
