import SwiftUI

struct WatchView: View {
    @StateObject private var watchManager = WatchManager()
    
    var body: some View {
        TabView {
            // Left Door Tab
            WatchEntityView(viewModel: watchManager, entityType: .door(.left))
                .tabItem {
                    Label("Left", systemImage: "garage")
                }
            
            // Right Door Tab  
            WatchEntityView(viewModel: watchManager, entityType: .door(.right))
                .tabItem {
                    Label("Right", systemImage: "garage")
                }
            
            // Alarm Tab
            WatchEntityView(viewModel: watchManager, entityType: .alarm)
                .tabItem {
                    Label("Alarm", systemImage: "shield")
                }
        }
        .onAppear {
            watchManager.fetchInitialState()
        }
    }
}

#Preview {
    WatchView()
}
