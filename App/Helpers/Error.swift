import Foundation

struct ResponseDetailedError: Codable, CustomStringConvertible {
  var path: String
  var error: String?
  var method: String?
  var queryString: String?

  var description: String {
    var desc = "path: \(path)"
    if let error = error {
      desc += ", error: \(error)"
    }
    if let method = method {
      desc += ", method: \(method)"
    }
    if let queryString = queryString {
      desc += ", queryString: \(queryString)"
    }
    return desc
  }
}

struct HTTPErrorDetails: Sendable {
  private static let responseBodyLimit = 4096
  private static let plainTextMessageLimit = 200

  let statusCode: Int
  let responseBody: String
  let requestID: String?
  let method: String?
  let url: String?
  /// Human-readable message extracted from the response body, if any.
  let serverMessage: String?

  init(
    statusCode: Int, responseBody: String, requestID: String?,
    method: String? = nil, url: URL? = nil
  ) {
    self.statusCode = statusCode
    if responseBody.count > Self.responseBodyLimit {
      self.responseBody =
        String(responseBody.prefix(Self.responseBodyLimit)) + "\n[response body truncated]"
    } else {
      self.responseBody = responseBody
    }
    self.requestID = requestID
    self.method = method
    self.url = url?.absoluteString
    self.serverMessage = Self.extractMessage(from: responseBody)
  }

  /// Pulls a readable message out of Bangumi API error bodies:
  /// - p1: `{"code": ..., "error": ..., "message": ..., "statusCode": ...}`
  /// - v0: `{"title": ..., "description": ..., "details": {"error": ...}}`
  /// Falls back to short non-HTML plain text bodies.
  static func extractMessage(from body: String) -> String? {
    let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    if let data = trimmed.data(using: .utf8),
      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    {
      var parts: [String] = []
      func append(_ value: Any?) {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !text.isEmpty, !parts.contains(text)
        else { return }
        parts.append(text)
      }
      append(object["message"])
      append(object["description"])
      if let details = object["details"] as? [String: Any] {
        append(details["error"])
      } else {
        append(object["details"])
      }
      if parts.isEmpty {
        append(object["error"])
        append(object["title"])
      }
      return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }
    guard trimmed.count <= plainTextMessageLimit, !trimmed.hasPrefix("<") else { return nil }
    return trimmed
  }

  var userMessage: String {
    if (500...599).contains(statusCode) {
      return "服务器暂时不可用（HTTP \(statusCode)），请稍后再试"
    }
    return "请求失败（HTTP \(statusCode)），请稍后再试"
  }

  var diagnosticDescription: String {
    var text = ""
    if let method, let url {
      text += "request: \(method) \(url)\n"
    }
    text += "code: \(statusCode)"
    if !responseBody.isEmpty {
      text += "\nresponse: \(responseBody)"
    }
    if let requestID {
      text += "\nrequestID: \(requestID)"
    }
    return text
  }
}

enum ChiiError: Error, CustomStringConvertible, LocalizedError, Sendable {
  case uninitialized
  case requireLogin
  case network(String)
  case request(String)
  case badRequest(HTTPErrorDetails)
  case notAuthorized(String)
  case forbidden(HTTPErrorDetails)
  case notFound(HTTPErrorDetails)
  case conflict(HTTPErrorDetails)
  case http(HTTPErrorDetails)
  case generic(String)
  case notice(String)
  case ignore(String)

  init(request: String) {
    self = .request(request)
  }

  init(networkError error: NSError) {
    switch error.code {
    case NSURLErrorNotConnectedToInternet:
      self = .network("没有网络连接，请检查网络设置或权限后重试")
    case NSURLErrorTimedOut:
      self = .network("请求超时，请稍后再试")
    case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
      self = .network("无法解析服务器地址，请稍后再试")
    case NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost:
      self = .network("无法连接到服务器，请检查网络后重试")
    case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate,
      NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot,
      NSURLErrorServerCertificateNotYetValid, NSURLErrorClientCertificateRejected,
      NSURLErrorClientCertificateRequired, NSURLErrorCannotLoadFromNetwork:
      self = .network("无法建立安全连接，请检查网络环境或稍后再试")
    case NSURLErrorCancelled:
      self = .ignore("请求已取消")
    default:
      self = .network("网络请求失败，请稍后再试")
    }
  }

  init(message: String) {
    self = .generic(message)
  }

  init(notice: String) {
    self = .notice(notice)
  }

  init(ignore: String) {
    self = .ignore(ignore)
  }

  init(
    code: Int, response: String, requestID: String?,
    method: String? = nil, url: URL? = nil
  ) {
    let details = HTTPErrorDetails(
      statusCode: code,
      responseBody: response,
      requestID: requestID,
      method: method,
      url: url
    )
    switch code {
    case 400:
      self = .badRequest(details)
    case 401:
      self = .requireLogin
    case 403:
      self = .forbidden(details)
    case 404:
      self = .notFound(details)
    case 409:
      self = .conflict(details)
    default:
      self = .http(details)
    }
  }

  var userMessage: String {
    switch self {
    case .uninitialized:
      return "客户端尚未准备好，请稍后再试"
    case .requireLogin, .notAuthorized:
      return "登录状态已失效，请重新登录"
    case .network(let message), .generic(let message), .notice(let message):
      return message
    case .request:
      return "请求处理失败，请稍后再试"
    case .badRequest:
      return "请求参数有误，请检查后重试"
    case .forbidden:
      return "请求被拒绝，请检查权限"
    case .notFound:
      return "请求的内容不存在"
    case .conflict:
      return "请求与当前状态冲突，请刷新后重试"
    case .http(let details):
      return details.userMessage
    case .ignore(let message):
      return message
    }
  }

  var diagnosticDescription: String {
    switch self {
    case .uninitialized:
      return "Client not initialized"
    case .requireLogin:
      return "Please login with Bangumi"
    case .network(let message):
      return message
    case .request(let message):
      return "Request Error!\n\(message)"
    case .badRequest(let details):
      return "Bad Request!\n\(details.diagnosticDescription)"
    case .notAuthorized(let error):
      return "Unauthorized!\n\(error)"
    case .forbidden(let details):
      return "Forbidden!\n\(details.diagnosticDescription)"
    case .notFound(let details):
      return "Not Found!\n\(details.diagnosticDescription)"
    case .conflict(let details):
      return "Conflict!\n\(details.diagnosticDescription)"
    case .http(let details):
      return details.diagnosticDescription
    case .generic(let message):
      return message
    case .notice(let message):
      return "Error: \(message)"
    case .ignore(let message):
      return "Ignore Error: \(message)"
    }
  }

  /// HTTP context for errors that came from an API response.
  var httpDetails: HTTPErrorDetails? {
    switch self {
    case .badRequest(let details), .forbidden(let details), .notFound(let details),
      .conflict(let details), .http(let details):
      return details
    default:
      return nil
    }
  }

  /// Server-provided explanation to show under `userMessage`, if any.
  var serverMessage: String? {
    httpDetails?.serverMessage
  }

  var description: String {
    diagnosticDescription
  }

  var errorDescription: String? {
    userMessage
  }

  var isRetryable: Bool {
    switch self {
    case .network(let msg):
      return msg == "请求超时，请稍后再试" || msg == "无法连接到服务器，请检查网络后重试"
    case .notice(let msg):
      return msg == "请求超时，请稍后再试" || msg == "请求过于频繁，请稍后再试"
    case .http(let details):
      return details.statusCode == 502 || details.statusCode == 503
        || details.statusCode == 504
    default:
      return false
    }
  }
}
