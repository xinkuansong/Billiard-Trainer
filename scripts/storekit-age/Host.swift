import SwiftUI

// This host runs the unchanged membership service with a test identity only.
// HTTP session recovery is exercised separately by the iOS AuthStateTests.
struct TestOwner { let id: String }
enum AuthPhase { case authenticated(TestOwner), offlineAccount(TestOwner), guest }
final class AuthState { @Published var phase = AuthPhase.guest }

@main struct AgeHost: App {
    var body: some Scene { WindowGroup { Text("CuePhys StoreKitTest") } }
}
