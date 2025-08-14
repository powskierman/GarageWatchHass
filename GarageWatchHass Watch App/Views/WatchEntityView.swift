//
//  WatchEntityView.swift
//  GarageWatchHass Watch App
//
//  Created by Michel Lapointe on 2024-01-23.
//

import SwiftUI
import HassWatchFramework

struct WatchEntityView: View {
    @ObservedObject var viewModel: WatchManager
    let entityType: EntityType
    @State private var showingAlarmConfirmation = false
    @State private var isPressed = false // New state variable for color change

    var body: some View {
        Button(action: {
            isPressed = true // Change color when pressed
            handleButtonPress()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isPressed = false // Revert color back after 500ms
            }
        }) {
            VStack {
                if viewModel.hasErrorOccurred {
                    Text("Connection Error")
                        .foregroundColor(.pink)
                        .font(.caption2)
                        .padding(.bottom, 2)
                        .multilineTextAlignment(.center)
                }
                
                entityImage
                    .foregroundColor(.white)
                Text(entityLabel)
                    .font(.caption)
                
                // Debug info
                Text(debugInfo)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .opacity(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isPressed ? Color.yellow : entityBackgroundColor) // Use isPressed to determine background color
        .confirmationDialog("Confirm Alarm Change", isPresented: $showingAlarmConfirmation) {
            Button("Confirm", role: .destructive) {
                toggleAlarmState()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
    
    private var entityImage: some View {
        Group {
            switch entityType {
            case .door(let doorType):
                let isClosed = doorType == .left ? viewModel.leftDoorClosed : viewModel.rightDoorClosed
                // Create a custom garage door appearance with rectangles
                VStack(spacing: 2) {
                    Rectangle()
                        .frame(height: 12)
                        .foregroundColor(isClosed ? .white : .white.opacity(0.7))
                    Rectangle()
                        .frame(height: 12)
                        .foregroundColor(isClosed ? .white : .white.opacity(0.7))
                    Rectangle()
                        .frame(height: 12)
                        .foregroundColor(isClosed ? .white : .white.opacity(0.7))
                }
                .frame(width: 60, height: 50)
                .background(Color.black.opacity(0.1))
                .cornerRadius(4)
            case .alarm:
                Image(systemName: viewModel.alarmOff ? "shield.slash" : "shield.fill")
                    .font(.system(size: 50, weight: .light))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 50)
            }
        }
    }
    
    private var entityLabel: String {
        switch entityType {
        case .door(let doorType):
            return doorType == .left ? "Left Door" : "Right Door"
        case .alarm:
            return "Alarm"
        }
    }
    
    private var entityBackgroundColor: Color {
        switch entityType {
        case .door(let doorType):
            let isClosed = doorType == .left ? viewModel.leftDoorClosed : viewModel.rightDoorClosed
            return isClosed ? Color.cyan : Color.orange  // Orange for open doors, cyan for closed
        case .alarm:
            return viewModel.alarmOff ? Color.cyan : Color.orange  // Orange for alarm on, cyan for alarm off
        }
    }
    
    
    private var debugInfo: String {
        switch entityType {
        case .door(let doorType):
            let isClosed = doorType == .left ? viewModel.leftDoorClosed : viewModel.rightDoorClosed
            let status = isClosed ? "Closed" : "Open"
            return "\(doorType == .left ? "L" : "R"): \(status)"
        case .alarm:
            let status = viewModel.alarmOff ? "Off" : "On"
            return "Alarm: \(status)"
        }
    }
    
    private func handleButtonPress() {
        switch self.entityType {
        case .door(let doorType):
            viewModel.toggleGarageDoor(doorType)
        case .alarm:
            self.showingAlarmConfirmation = true
        }
    }
    
    private func callScript(_ scriptId: String) {
        let entityId = "script.\(scriptId)"
        // Use the existing viewModel instance instead of WatchManager.shared
        // This would need to be implemented if needed
    }
    
    private func toggleSwitch(entityId: String) {
        print("[WatchEntityView] Toggling switch for \(entityId)")
        // Use consolidated WatchManager API instead of direct REST calls
        viewModel.toggleSwitch(entityId: entityId)
    }
    private func toggleAlarmState() {
        viewModel.toggleAlarm()
    }
}
