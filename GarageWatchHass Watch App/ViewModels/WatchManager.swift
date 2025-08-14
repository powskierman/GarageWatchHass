import Foundation
import WatchConnectivity
import HassWatchFramework
import Combine

enum WatchCallStatus {
    case pending
    case success
    case failure
}

@MainActor
class WatchManager: NSObject, ObservableObject {
    
    // Published properties (same as phone app)
    @Published var leftDoorClosed: Bool = true
    @Published var rightDoorClosed: Bool = true
    @Published var alarmOff: Bool = true
    @Published var lastCallStatus: WatchCallStatus = .pending
    @Published var error: Error?
    @Published var hasErrorOccurred: Bool = false
    @Published var lastUpdateTime: Date?
    
    // REST client properties (fallback when phone not available)
    private let baseURL: URL
    private let authToken: String
    private var wcSession: WCSession?
    
    override init() {
        // Load REST configuration from Secrets.plist (same as phone)
        guard let secretsPath = Bundle.main.path(forResource: "Secrets", ofType: "plist"),
              let secrets = NSDictionary(contentsOfFile: secretsPath) as? [String: Any],
              let serverURLString = secrets["RESTURL"] as? String,
              let authToken = secrets["authToken"] as? String,
              let baseURL = URL(string: serverURLString) else {
            fatalError("Invalid or missing configuration in Secrets.plist on Watch.")
        }
        
        self.baseURL = baseURL
        self.authToken = authToken
        
        super.init()
        
        setupWatchConnectivity()
        print("[WatchManager] Initialized with REST client")
    }
    
    // MARK: - Watch Connectivity Setup
    
    private func setupWatchConnectivity() {
        if WCSession.isSupported() {
            wcSession = WCSession.default
            wcSession?.delegate = self
            wcSession?.activate()
        }
    }
    
    private var isCompanionAppReachable: Bool {
        guard let session = wcSession else { return false }
        return session.isReachable && session.activationState == .activated
    }
    
    // MARK: - Public Methods
    
    func fetchInitialState() {
        print("[WatchManager] Fetching initial state for all entities")
        lastCallStatus = .pending
        
        // Always use direct REST for now since WatchConnectivity isn't working reliably
        Task {
            await fetchStateDirectly()
        }
    }
    
    func toggleGarageDoor(_ door: Door) {
        let entityId = door == .left ? "switch.left_garage_door" : "switch.right_garage_door"
        executeAction(entityId: entityId, actionType: "switch")
    }
    
    func toggleAlarm() {
        let entityId = alarmOff ? "switch.alarm_on" : "switch.alarm_off"
        executeAction(entityId: entityId, actionType: "switch")
    }
    
    func toggleSwitch(entityId: String) {
        executeAction(entityId: entityId, actionType: "switch")
    }
    
    // MARK: - Action Execution
    
    private func executeAction(entityId: String, actionType: String) {
        print("[WatchManager] Executing \(actionType) action: \(entityId)")
        lastCallStatus = .pending
        
        Task {
            do {
                // Execute the action - always use switch toggle for both doors and alarm
                try await toggleSwitchDirectly(entityId: entityId)
                
                // Wait a moment for the action to complete
                try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
                
                // Refresh state to get updated values
                await fetchStateDirectly()
                
            } catch {
                await MainActor.run {
                    self.lastCallStatus = .failure
                    self.error = error
                    self.hasErrorOccurred = true
                    print("[WatchManager] Error executing action: \(error)")
                }
            }
        }
    }
    
    // MARK: - Direct REST API Calls (same pattern as phone app)
    
    private func fetchStateDirectly() async {
        print("[WatchManager] Using direct REST API calls")
        
        let sensors = [
            "binary_sensor.left_door_sensor",
            "binary_sensor.right_door_sensor",
            "binary_sensor.reversed_sensor"
        ]
        
        await MainActor.run {
            self.lastCallStatus = .pending
        }
        
        do {
            // Fetch all states concurrently (same as phone app)
            try await withThrowingTaskGroup(of: HAEntity.self) { group in
                for entityId in sensors {
                    group.addTask {
                        try await self.fetchSingleStateWithRetry(entityId: entityId)
                    }
                }
                
                for try await entity in group {
                    await MainActor.run {
                        self.processState(entity)
                    }
                }
            }
            
            await MainActor.run {
                self.lastCallStatus = .success
                self.error = nil
                self.hasErrorOccurred = false
                self.lastUpdateTime = Date()
                print("[WatchManager] Successfully fetched all states")
            }
            
        } catch {
            await MainActor.run {
                self.lastCallStatus = .failure
                self.error = error
                self.hasErrorOccurred = true
                print("[WatchManager] Error fetching states: \(error)")
            }
        }
    }
    
    private func fetchSingleStateWithRetry(entityId: String, attempt: Int = 1) async throws -> HAEntity {
        let maxRetries = 3
        
        do {
            return try await withCheckedThrowingContinuation { continuation in
                HassRestClient(baseURL: baseURL, authToken: authToken).fetchState(entityId: entityId) { result in
                    continuation.resume(with: result)
                }
            }
        } catch {
            if attempt < maxRetries {
                let delay = Double(attempt) * 1.0 // 1s, 2s, 3s delays
                print("[WatchManager] Retry \(attempt)/\(maxRetries) for \(entityId) in \(delay)s")
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                return try await fetchSingleStateWithRetry(entityId: entityId, attempt: attempt + 1)
            } else {
                throw error
            }
        }
    }
    
    
    private func toggleSwitchDirectly(entityId: String) async throws {
        try await withCheckedThrowingContinuation { continuation in
            HassRestClient(baseURL: baseURL, authToken: authToken).callService(domain: "switch", service: "toggle", entityId: entityId) { result in
                continuation.resume(with: result)
            }
        }
    }
    
    // MARK: - State Processing (same as phone app)
    
    private func processState(_ entity: HAEntity) {
        print("[WatchManager] Processing state for entity: \(entity.entityId) = \(entity.state)")
        
        switch entity.entityId {
        case "binary_sensor.left_door_sensor":
            leftDoorClosed = entity.state == "off"
        case "binary_sensor.right_door_sensor":
            rightDoorClosed = entity.state == "off"
        case "binary_sensor.reversed_sensor":
            alarmOff = entity.state == "off"
        default:
            print("[WatchManager] Unknown entity: \(entity.entityId)")
        }
    }
    
    // MARK: - Convenience Methods
    
    var isLoading: Bool {
        lastCallStatus == .pending
    }
    
    var connectionStatusMessage: String {
        switch lastCallStatus {
        case .pending:
            return "Loading..."
        case .success:
            if let lastUpdate = lastUpdateTime {
                let formatter = DateFormatter()
                formatter.timeStyle = .short
                return "Updated \(formatter.string(from: lastUpdate))"
            }
            return "Connected"
        case .failure:
            return "Error"
        }
    }
}

// MARK: - WCSessionDelegate
extension WatchManager: WCSessionDelegate {
    
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        print("[WatchManager] WCSession activation: \(activationState.rawValue)")
        if let error = error {
            print("[WatchManager] WCSession activation error: \(error)")
        }
    }
    
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        // Handle messages from iPhone if connectivity improves
        print("[WatchManager] Received message from iPhone: \(message)")
    }
}
