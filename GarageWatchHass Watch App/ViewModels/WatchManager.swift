//
//  WatchManager.swift
//  GarageWatchHass Watch App
//
//  Created by Michel Lapointe on 2024-02-13.
//

import SwiftUI
import Combine
import WatchConnectivity
import HassWatchFramework

class WatchManager: NSObject, ObservableObject {
    @Published var leftDoorClosed: Bool = true
    @Published var rightDoorClosed: Bool = true
    @Published var alarmOff: Bool = true
    @Published var error: Error?
    @Published var hasErrorOccurred: Bool = false
    @Published var errorMessage: String?
    @Published var lastCallStatus: CallStatus = .pending
    @Published var isPhoneReachable: Bool = false
    
    private var restClient: HassRestClient?
    private var cancellables = Set<AnyCancellable>()
    private var initializationFailed = false
    private var wcSession: WCSession?
    
    static let shared = WatchManager()
    
    // Constants - matching phone app
    private struct Constants {
        static let entityIds = [
            "binary_sensor.left_door_sensor",
            "binary_sensor.right_door_sensor",
            "binary_sensor.reversed_sensor"  // Fixed: was alarm_sensor
        ]
        static let maxRetries = 3
        static let baseDelay = 1.0
    }
    
    // Retry tracking
    private var retryAttempts: [String: Int] = [:]

    override init() {
        super.init()
        self.restClient = HassRestClient.shared
        setupWatchConnectivity()
        print("[WatchManager] Initialized with REST client and WatchConnectivity.")

        if restClient == nil {
            print("[WatchManager] Failed to initialize HassRestClient.")
            self.errorMessage = "Failed to initialize HassRestClient"
        } else {
            print("[WatchManager] Fetching initial state.")
            fetchInitialState()
        }
    }
<<<<<<< Updated upstream
    
    private func setupWatchConnectivity() {
        if WCSession.isSupported() {
            wcSession = WCSession.default
            wcSession?.delegate = self
            wcSession?.activate()
        }
=======

    func fetchInitialState() {
        print("[WatchManager] Fetching initial state for all entities")
        fetchState(for: "binary_sensor.left_door_sensor") { self.leftDoorClosed = $0 }
        fetchState(for: "binary_sensor.right_door_sensor") { self.rightDoorClosed = $0 }
        fetchState(for: "binary_sensor.reversed_sensor") { self.alarmOff = $0 }  // Fixed: was alarm_sensor
>>>>>>> Stashed changes
    }

    func fetchInitialState() {
        // Try WatchConnectivity first if phone is reachable
        if isPhoneReachable {
            requestStateFromPhone()
        } else {
            // Fall back to direct REST calls
            fetchStateWithRetry(for: "binary_sensor.left_door_sensor") { self.leftDoorClosed = $0 }
            fetchStateWithRetry(for: "binary_sensor.right_door_sensor") { self.rightDoorClosed = $0 }
            fetchStateWithRetry(for: "binary_sensor.reversed_sensor") { self.alarmOff = $0 }  // Fixed entity ID
        }
    }
    
    private func requestStateFromPhone() {
        guard let session = wcSession, session.isReachable else {
            print("[WatchManager] Phone not reachable, falling back to REST")
            fetchInitialState()
            return
        }
        
        let message = ["action": "requestState"]
        session.sendMessage(message, replyHandler: { [weak self] reply in
            DispatchQueue.main.async {
                self?.processPhoneStateUpdate(reply)
            }
        }) { [weak self] error in
            print("[WatchManager] Failed to request state from phone: \(error)")
            // Fall back to REST
            self?.fetchInitialState()
        }
    }

    private func fetchStateWithRetry(for entityId: String, attempt: Int = 1, update: @escaping (Bool) -> Void) {
        guard let restClient = restClient else {
<<<<<<< Updated upstream
            handleError("RestClient is nil", for: entityId)
            return
        }

        restClient.fetchState(entityId: entityId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let entity):
                    print("[WatchManager] Fetched state for \(entityId): \(entity.state)")
                    update(entity.state == "off")
                    self?.retryAttempts[entityId] = 0
                    self?.clearError()
                    
                case .failure(let error):
                    print("[WatchManager] Error fetching state for \(entityId): \(error)")
                    
                    if attempt < Constants.maxRetries {
                        let delay = Constants.baseDelay * Double(attempt)
                        print("[WatchManager] Retrying \(entityId) in \(delay)s (\(attempt)/\(Constants.maxRetries))")
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            self?.fetchStateWithRetry(for: entityId, attempt: attempt + 1, update: update)
                        }
                    } else {
                        self?.handleError("Failed to fetch state after \(Constants.maxRetries) attempts", for: entityId)
                    }
=======
            print("[WatchManager] RestClient is nil.")
            DispatchQueue.main.async {
                self.errorMessage = "RestClient not available"
                self.hasErrorOccurred = true
            }
            return
        }

        print("[WatchManager] Fetching state for: \(entityId)")
        restClient.fetchState(entityId: entityId) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let entity):
                    let boolState = entity.state == "off"
                    print("[WatchManager] ✅ Fetched \(entityId): '\(entity.state)' -> \(boolState)")
                    update(boolState)
                    
                    // Clear any previous errors
                    if self.hasErrorOccurred {
                        self.errorMessage = nil
                        self.hasErrorOccurred = false
                    }
                    
                case .failure(let error):
                    print("[WatchManager] ❌ Error fetching \(entityId): \(error)")
                    self.errorMessage = "Failed to fetch \(entityId): \(error.localizedDescription)"
                    self.hasErrorOccurred = true
>>>>>>> Stashed changes
                }
            }
        }
    }

    func toggleSwitch(entityId: String) {
<<<<<<< Updated upstream
        lastCallStatus = .pending
        
        // Try WatchConnectivity first if phone is reachable
        if isPhoneReachable {
            sendCommandViaPhone(entityId: entityId)
        } else {
            // Fall back to direct REST call
            sendCommandDirectly(entityId: entityId)
        }
    }
    
    private func sendCommandViaPhone(entityId: String) {
        guard let session = wcSession, session.isReachable else {
            sendCommandDirectly(entityId: entityId)
            return
        }
        
        let message = ["action": "toggleSwitch", "entityId": entityId]
        session.sendMessage(message, replyHandler: { [weak self] reply in
            DispatchQueue.main.async {
                if let success = reply["success"] as? Bool, success {
                    self?.lastCallStatus = .success
                    self?.requestStateFromPhone()  // Refresh state
                } else {
                    self?.handleError("Command failed on phone", for: entityId)
                }
            }
        }) { [weak self] error in
            print("[WatchManager] Phone command failed, trying direct: \(error)")
            self?.sendCommandDirectly(entityId: entityId)
        }
    }
    
    private func sendCommandDirectly(entityId: String) {
        guard let restClient = restClient else {
            handleError("RestClient is nil", for: entityId)
            return
        }
        
        restClient.callService(domain: "switch", service: "toggle", entityId: entityId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success():
                    print("[WatchManager] Successfully toggled \(entityId)")
                    self?.lastCallStatus = .success
                    self?.clearError()
                    // Refresh only the affected entity state
                    self?.refreshEntityState(entityId)
                    
                case .failure(let error):
                    print("[WatchManager] Error toggling \(entityId): \(error)")
                    self?.handleError("Failed to toggle \(entityId)", for: entityId)
=======
        guard let restClient = restClient else {
            print("[WatchManager] RestClient is nil.")
            DispatchQueue.main.async {
                self.errorMessage = "RestClient not available"
                self.hasErrorOccurred = true
                self.lastCallStatus = .failure
            }
            return
        }

        print("[WatchManager] Toggling switch: \(entityId)")
        lastCallStatus = .pending
        
        restClient.callService(domain: "switch", service: "toggle", entityId: entityId) { result in
            DispatchQueue.main.async {
                switch result {
                case .success():
                    print("[WatchManager] ✅ Successfully toggled \(entityId)")
                    self.lastCallStatus = .success
                    self.errorMessage = nil
                    self.hasErrorOccurred = false
                    
                    // Refresh state after successful toggle
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self.fetchInitialState()
                    }
                    
                case .failure(let error):
                    print("[WatchManager] ❌ Error toggling \(entityId): \(error)")
                    self.lastCallStatus = .failure
                    self.errorMessage = "Failed to toggle \(entityId): \(error.localizedDescription)"
                    self.hasErrorOccurred = true
>>>>>>> Stashed changes
                }
            }
        }
    }

    func handleScriptAction(entityId: String) {
        print("[WatchManager] Handling script action for \(entityId)")
        lastCallStatus = .pending
        
        // Try WatchConnectivity first
        if isPhoneReachable {
            sendScriptViaPhone(entityId: entityId)
        } else {
            executeScriptDirectly(entityId: entityId)
        }
    }
    
    private func sendScriptViaPhone(entityId: String) {
        guard let session = wcSession, session.isReachable else {
            executeScriptDirectly(entityId: entityId)
            return
        }
        
        let message = ["action": "executeScript", "entityId": entityId]
        session.sendMessage(message, replyHandler: { [weak self] reply in
            DispatchQueue.main.async {
                if let success = reply["success"] as? Bool, success {
                    self?.lastCallStatus = .success
                } else {
                    self?.handleError("Script execution failed on phone", for: entityId)
                }
            }
        }) { [weak self] error in
            print("[WatchManager] Phone script failed, trying direct: \(error)")
            self?.executeScriptDirectly(entityId: entityId)
        }
    }
    
    private func executeScriptDirectly(entityId: String) {
        restClient?.callScript(entityId: entityId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success():
                    print("[WatchManager] Script executed successfully")
                    self?.lastCallStatus = .success
                    self?.clearError()
                case .failure(let error):
                    print("[WatchManager] Error executing script \(entityId): \(error)")
                    self?.handleError("Failed to execute script", for: entityId)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func refreshEntityState(_ entityId: String) {
        let update: (Bool) -> Void
        
        switch entityId {
        case "switch.left_garage_door":
            update = { self.leftDoorClosed = $0 }
            fetchStateWithRetry(for: "binary_sensor.left_door_sensor", update: update)
        case "switch.right_garage_door":
            update = { self.rightDoorClosed = $0 }
            fetchStateWithRetry(for: "binary_sensor.right_door_sensor", update: update)
        case let id where id.contains("alarm"):
            update = { self.alarmOff = $0 }
            fetchStateWithRetry(for: "binary_sensor.reversed_sensor", update: update)
        default:
            break
        }
    }
    
    private func handleError(_ message: String, for entityId: String? = nil) {
        lastCallStatus = .failure
        errorMessage = message
        hasErrorOccurred = true
        
        if let entityId = entityId {
            retryAttempts[entityId] = (retryAttempts[entityId] ?? 0) + 1
        }
    }
    
    private func clearError() {
        errorMessage = nil
        hasErrorOccurred = false
    }
    
    private func processPhoneStateUpdate(_ data: [String: Any]) {
        if let leftClosed = data["leftDoorClosed"] as? Bool {
            leftDoorClosed = leftClosed
        }
        if let rightClosed = data["rightDoorClosed"] as? Bool {
            rightDoorClosed = rightClosed
        }
        if let alarmState = data["alarmOff"] as? Bool {
            alarmOff = alarmState
        }
        clearError()
    }
}

// MARK: - WCSessionDelegate

extension WatchManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            if let error = error {
                print("[WatchManager] WCSession activation failed: \(error)")
                self.isPhoneReachable = false
            } else {
                print("[WatchManager] WCSession activated with state: \(activationState.rawValue)")
                self.isPhoneReachable = session.isReachable
            }
        }
    }
    
    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
            print("[WatchManager] Phone reachability changed: \(session.isReachable)")
        }
    }
    
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        DispatchQueue.main.async {
            if let action = message["action"] as? String {
                switch action {
                case "stateUpdate":
                    self.processPhoneStateUpdate(message)
                default:
                    print("[WatchManager] Unknown message action: \(action)")
                }
            }
        }
    }
}