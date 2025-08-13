//
//  WatchView.swift
//  GarageWatchHass Watch App
//
//  Created by Michel Lapointe on 2024-01-23.
//

import SwiftUI

struct WatchView: View {
    @ObservedObject var watchViewModel: WatchManager

    var body: some View {
        TabView {
            // Left Door Tab
            WatchEntityView(viewModel: watchViewModel, entityType: .door(.left))
                .tabItem {
                    Label("Left Door", systemImage: "garage")
                }

            // Right Door Tab
            WatchEntityView(viewModel: watchViewModel, entityType: .door(.right))
                .tabItem {
                    Label("Right Door", systemImage: "garage")
                }

            // Alarm Tab
            WatchEntityView(viewModel: watchViewModel, entityType: .alarm)
                .tabItem {
                    Label("Alarm", systemImage: "alarm")
                }
        }
        .navigationTitle(connectionStatus)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {
                    print("[WatchView] Manual refresh requested")
                    watchViewModel.fetchInitialState()
                }) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundColor(.blue)
                }
            }
        }
    }
    
    private var connectionStatus: String {
        if watchViewModel.isPhoneReachable {
            return "📱 Connected"
        } else if watchViewModel.isPolling {
            return "🌐 Polling"
        } else {
            return "🌐 Direct"
        }
    }
}
