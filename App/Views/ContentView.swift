import OSLog
import SwiftUI

struct ContentView: View {
  @AppStorage("isAuthenticated") var isAuthenticated: Bool = false
  @AppStorage("profile") var profile: Profile = Profile()
  @AppStorage("blocklist") var blocklist: [Int] = []

  @State private var notifier = Notifier.shared

  private func refreshProfile() async -> Bool {
    if !isAuthenticated {
      return false
    }
    do {
      profile = try await AuthService.refreshProfile()
      Logger.api.info("refresh profile success: \(profile.rawValue)")
      return true
    } catch ChiiError.requireLogin {
      Notifier.shared.notify(message: "请登录")
    } catch let error as ChiiError {
      Logger.api.warning("refresh profile failed: \(error.diagnosticDescription)")
      Notifier.shared.alert(error: error)
    } catch {
      Logger.api.warning("refresh profile failed: \(error)")
      Notifier.shared.alert(error: ChiiError(request: "refresh profile failed: \(error)"))
    }
    return false
  }

  private func refreshBlocklist() async {
    if !isAuthenticated {
      return
    }
    do {
      blocklist = try await AccountService.getBlockList()
    } catch {
      Notifier.shared.notify(message: "获取黑名单列表失败", type: .error)
      Logger.api.warning("refresh blocklist failed: \(error)")
    }
  }

  var body: some View {
    Group {
      if #available(iOS 18.0, *) {
        MainView()
      } else {
        OldTabView()
      }
    }
    .overlay {
      NotificationOverlayView()
    }
    .alert("出错了", isPresented: $notifier.hasAlert) {
      Button("复制错误详情") {
        Notifier.shared.copyCurrentErrorReport()
      }
      Button("好", role: .cancel) {
        Notifier.shared.vanishError()
      }
    } message: {
      Text(notifier.currentErrorMessage)
    }
    .overlay(
      ShakeHandler()
        .allowsHitTesting(false)
        .frame(width: 0, height: 0)
    )
    .onReceive(
      NotificationCenter.default.publisher(for: AuthService.authorizationDidUpdateNotification)
    ) { _ in
      Task {
        await refreshBlocklist()
      }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: APIClient.authenticationRequiredNotification)
    ) { notification in
      guard let generation = (notification.object as? NSNumber)?.uint64Value else { return }
      Task {
        await AuthService.invalidateSession(expectedCredentialGeneration: generation)
      }
    }
    .task {
      guard await refreshProfile() else { return }
      await refreshBlocklist()
    }
  }
}
