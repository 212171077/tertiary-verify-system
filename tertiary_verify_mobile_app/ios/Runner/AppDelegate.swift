import UIKit
import Flutter
import Security

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      registerVerificationSharing(controller)
      LocalDataChannel.register(controller.binaryMessenger)
      registerReportHistoryChannel(controller)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func registerVerificationSharing(_ controller: FlutterViewController) {
    FlutterMethodChannel(
      name: "tertiary_verify/verification_share",
      binaryMessenger: controller.binaryMessenger
    ).setMethodCallHandler { [weak controller] call, result in
      guard call.method == "shareImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let arguments = call.arguments as? [String: Any],
            let png = arguments["png"] as? FlutterStandardTypedData,
            !png.data.isEmpty, png.data.count <= 16 * 1024 * 1024,
            let image = UIImage(data: png.data),
            let controller = controller else {
        result(FlutterError(code: "INVALID_IMAGE", message: "Invalid verification image.", details: nil))
        return
      }
      // A UIImage is handed to the OS share sheet; no temporary file or
      // photo-library permission is required.
      DispatchQueue.main.async {
        var presenter: UIViewController = controller
        while let presented = presenter.presentedViewController {
          presenter = presented
        }
        guard presenter.viewIfLoaded?.window != nil else {
          result(FlutterError(code: "SHARE_UNAVAILABLE", message: "Image sharing is unavailable.", details: nil))
          return
        }
        let sheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let popover = sheet.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(
            x: presenter.view.bounds.midX, y: presenter.view.bounds.midY,
            width: 1, height: 1
          )
          popover.permittedArrowDirections = []
        }
        sheet.completionWithItemsHandler = { _, _, _, error in
          if error != nil {
            result(FlutterError(code: "SHARE_UNAVAILABLE", message: "Image sharing is unavailable.", details: nil))
          } else {
            result(nil)
          }
        }
        presenter.present(sheet, animated: true)
      }
    }
  }
}

// Only public directory and bookmark labels are accepted by this channel.
private enum LocalDataChannel {
  static let keys: Set<String> = ["public-directory-v1", "student-bookmarks-v1"]
  static let maxBytes = 10 * 1024 * 1024

  static func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "tertiary_verify/local_data", binaryMessenger: messenger)
    let queue = DispatchQueue(label: "tertiary_verify.local_data")
    channel.setMethodCallHandler { call, result in
      guard let args = call.arguments as? [String: Any],
            let key = args["key"] as? String, keys.contains(key) else {
        result(FlutterError(code: "INVALID_KEY", message: "Unknown local data key", details: nil))
        return
      }
      queue.async {
        func finish(_ value: Any?) {
          DispatchQueue.main.async { result(value) }
        }
        do {
          let fm = FileManager.default
          var dir = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                               appropriateFor: nil, create: true).appendingPathComponent("student-tools", isDirectory: true)
          try fm.createDirectory(at: dir, withIntermediateDirectories: true)
          var resources = URLResourceValues()
          resources.isExcludedFromBackup = true
          try dir.setResourceValues(resources)
          let file = dir.appendingPathComponent(key + ".json")
          switch call.method {
          case "read":
            guard fm.fileExists(atPath: file.path) else { finish(nil); return }
            let data = try Data(contentsOf: file)
            guard data.count <= maxBytes, let value = String(data: data, encoding: .utf8) else {
              finish(FlutterError(code: "LOCAL_DATA", message: "Invalid local data", details: nil))
              return
            }
            finish(value)
          case "write":
            guard let value = args["value"] as? String, let data = value.data(using: .utf8),
                  data.count <= maxBytes else {
              finish(FlutterError(code: "LOCAL_DATA", message: "Invalid local data", details: nil))
              return
            }
            try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            finish(nil)
          case "remove":
            if fm.fileExists(atPath: file.path) { try fm.removeItem(at: file) }
            finish(nil)
          default: finish(FlutterMethodNotImplemented)
          }
        } catch {
          finish(FlutterError(code: "LOCAL_DATA", message: "Local storage is unavailable", details: nil))
        }
      }
    }
  }
}

private func registerReportHistoryChannel(_ controller: FlutterViewController) {
  let channel = FlutterMethodChannel(
    name: "tertiary_verify/report_history",
    binaryMessenger: controller.binaryMessenger
  )
  let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "tertiary_verify") + ".report-history",
    kSecAttrAccount as String: "v1"
  ]
  func failure(_ result: FlutterResult) {
    // Never expose reference numbers or underlying Keychain data in errors.
    result(FlutterError(code: "report_history_unavailable",
                        message: "Secure report history unavailable", details: nil))
  }
  channel.setMethodCallHandler { call, result in
    switch call.method {
    case "read":
      var request = query
      request[kSecReturnData as String] = true
      request[kSecMatchLimit as String] = kSecMatchLimitOne
      var item: CFTypeRef?
      let status = SecItemCopyMatching(request as CFDictionary, &item)
      if status == errSecItemNotFound {
        result(nil)
      } else if status == errSecSuccess,
                let data = item as? Data,
                data.count <= 1024 * 1024,
                let value = String(data: data, encoding: .utf8) {
        result(value)
      } else {
        failure(result)
      }
    case "write":
      guard let value = call.arguments as? String,
            let data = value.data(using: .utf8),
            data.count <= 1024 * 1024 else {
        failure(result)
        return
      }
      let attributes: [String: Any] = [
        kSecValueData as String: data,
        // Device-only, excluded from migration/backup, accessible while unlocked.
        kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
      ]
      var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
      if status == errSecItemNotFound {
        var item = query
        attributes.forEach { item[$0.key] = $0.value }
        status = SecItemAdd(item as CFDictionary, nil)
      }
      if status == errSecSuccess { result(nil) } else { failure(result) }
    case "clear":
      let status = SecItemDelete(query as CFDictionary)
      if status == errSecSuccess || status == errSecItemNotFound {
        result(nil)
      } else {
        failure(result)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
