import Foundation
import OSLog
import SwiftUI

@MainActor
@Observable
class Notifier {
  enum ToastType {
    case success, error
  }

  struct Notification: Identifiable, Equatable {
    struct Action {
      let title: String
      let handler: @MainActor () -> Void
    }

    let id = UUID()
    let message: String
    let type: ToastType?
    let createdAt: Date
    let duration: TimeInterval
    let action: Action?
    let replacing: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.id == rhs.id
    }
  }

  static let shared = Notifier()

  var hasAlert: Bool = false
  var currentError: ChiiError? = nil
  private var currentErrorDate: Date? = nil
  var notifications: [Notification] = []
  private var pendingError: ChiiError? = nil

  func alert(error: ChiiError) {
    switch error {
    case .notice, .requireLogin:
      Logger.app.info("notice: \(error.diagnosticDescription)")
      self.notify(message: error.userMessage, type: .error)
    case .ignore:
      Logger.app.warning("ignore error: \(error.diagnosticDescription)")
    case .forbidden:
      // 403 is usually an expected business rejection (blocked, closed topic, no
      // permission): keep it non-blocking, but show the server's reason and let the
      // user copy the full report.
      Logger.app.warning("forbidden: \(error.diagnosticDescription)")
      let report = Self.report(for: error, at: Date())
      self.notify(
        message: error.serverMessage ?? error.userMessage,
        type: .error,
        action: Notification.Action(title: "复制") { [weak self] in
          UIPasteboard.general.string = report
          self?.notify(message: "错误详情已复制", type: .success)
        })
    default:
      Logger.app.error("alert: \(error.diagnosticDescription)")
      self.present(error)
    }
  }

  func alert(message: String) {
    Logger.app.error("alert: \(message)")
    self.present(ChiiError(message: message))
  }

  func alert(error: any Error) {
    if let chiiError = error as? ChiiError {
      self.alert(error: chiiError)
    } else {
      let nsError = error as NSError
      if nsError.domain == NSURLErrorDomain {
        self.alert(error: ChiiError(networkError: nsError))
        return
      }
      self.alert(error: ChiiError(request: String(describing: error)))
    }
  }

  /// Alert body: the localized summary plus the server's own explanation, if any.
  var currentErrorMessage: String {
    guard let error = currentError else { return "未知错误" }
    if let serverMessage = error.serverMessage, serverMessage != error.userMessage {
      return "\(error.userMessage)\n\n\(serverMessage)"
    }
    return error.userMessage
  }

  /// Plain-text report for bug reports: app/OS version, time, request context,
  /// and the full diagnostic payload.
  var currentErrorReport: String {
    guard let error = currentError else { return "" }
    return Self.report(for: error, at: currentErrorDate ?? Date())
  }

  static func report(for error: ChiiError, at date: Date) -> String {
    var lines = [
      "Bangumi Riff \(AppMetadata.version)",
      "iOS \(UIDevice.current.systemVersion)",
      "Time: \(date.ISO8601Format())",
      "Message: \(error.userMessage)",
    ]
    if let serverMessage = error.serverMessage {
      lines.append("Server: \(serverMessage)")
    }
    lines.append("")
    lines.append(error.diagnosticDescription)
    return lines.joined(separator: "\n")
  }

  func copyCurrentErrorReport() {
    UIPasteboard.general.string = currentErrorReport
    vanishError()
    notify(message: "错误详情已复制", type: .success)
  }

  func vanishError() {
    let nextError = self.pendingError
    self.pendingError = nil
    self.currentError = nil
    self.currentErrorDate = nil
    self.hasAlert = false
    if let nextError {
      DispatchQueue.main.async { [weak self] in
        self?.present(nextError)
      }
    }
  }

  private func present(_ error: ChiiError) {
    guard !self.hasAlert else {
      if self.currentError?.userMessage == error.userMessage
        || self.pendingError?.userMessage == error.userMessage
      {
        Logger.app.warning("coalesced duplicate alert")
      } else if self.pendingError == nil {
        self.pendingError = error
        Logger.app.warning("queued alert while another alert is presented")
      } else {
        Logger.app.warning("suppressed alert because the alert queue is full")
      }
      return
    }
    self.currentError = error
    self.currentErrorDate = Date()
    self.hasAlert = true
  }

  func notify(
    message: String,
    type: ToastType? = nil,
    duration: TimeInterval? = nil,
    action: Notification.Action? = nil
  ) {
    Logger.app.info("notify: \(message)")
    let notification = Notification(
      message: message,
      type: type,
      createdAt: Date(),
      duration: Self.displayDuration(for: message, action: action, override: duration),
      action: action,
      replacing: !self.notifications.isEmpty)
    if let type {
      Haptics.notify(type == .success ? .success : .error)
    }
    if !self.notifications.isEmpty {
      withAnimation(.overlayExit) {
        self.notifications.removeAll()
      }
    }
    withAnimation(.springy) {
      self.notifications.append(notification)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + notification.duration) { [weak self] in
      self?.dismiss(notification)
    }
  }

  func dismiss(_ notification: Notification) {
    withAnimation(.overlayExit) {
      self.notifications.removeAll(where: { $0.id == notification.id })
    }
  }

  private static func displayDuration(
    for message: String, action: Notification.Action?, override: TimeInterval?
  ) -> TimeInterval {
    if let override {
      return override
    }
    if action != nil {
      return 5
    }
    // Reading pace is ~14 chars/s clamped to 5–8s; short status confirmations settle quicker.
    let count = message.count
    if count <= 10 {
      return 3
    }
    return max(5, min(8, Double(count) / 14))
  }
}
