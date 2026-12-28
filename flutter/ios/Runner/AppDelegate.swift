import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HeyPetICloudBackup") {
      let channel = FlutterMethodChannel(name: "heypet/icloud_backup", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        ICloudBackup.queue.async {
          do {
            let value = try ICloudBackup.handle(call)
            DispatchQueue.main.async { result(value) }
          } catch {
            DispatchQueue.main.async { result(FlutterError(code: "icloud_backup", message: error.localizedDescription, details: nil)) }
          }
        }
      }
    }
  }
}

private enum ICloudBackup {
  static let queue = DispatchQueue(label: "heypet.icloud.backup", qos: .utility)
  private static let maxBytes = 128 * 1024 * 1024
  private static let manager = FileManager.default
  private static func failure(_ message: String) -> NSError {
    NSError(domain: "HeyPetICloudBackup", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
  }
  private static func directory() throws -> URL {
    guard manager.ubiquityIdentityToken != nil,
          let root = manager.url(forUbiquityContainerIdentifier: nil) else {
      throw failure("iCloud Drive 不可用，请登录 Apple 账号并启用 iCloud。")
    }
    return root.appendingPathComponent("Documents", isDirectory: true)
      .appendingPathComponent("HeyPet", isDirectory: true)
  }
  private static func valid(_ name: String) -> Bool {
    name.range(of: #"^haypet-backup-[0-9A-Za-z_-]{8,100}\.(json|zip)$"#,
      options: .regularExpression) != nil
  }
  static func handle(_ call: FlutterMethodCall) throws -> Any? {
    let dir = try directory()
    switch call.method {
    case "test": return nil
    case "list":
      guard manager.fileExists(atPath: dir.path) else { return [] as [[String: Any]] }
      let urls = try manager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey], options: [.skipsHiddenFiles])
      return try urls.filter { valid($0.lastPathComponent) }.compactMap { url -> [String: Any]? in
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
        guard values.isSymbolicLink != true else { return nil }
        var row: [String: Any] = ["name": url.lastPathComponent]
        if let size = values.fileSize { row["size"] = size }
        return row
      }
    case "upload", "download":
      guard let args = call.arguments as? [String: Any], let name = args["name"] as? String, valid(name) else {
        throw failure("无效备份文件名")
      }
      let url = dir.appendingPathComponent(name, isDirectory: false)
      let coordinator = NSFileCoordinator(filePresenter: nil)
      var coordinationError: NSError?
      var operationError: Error?
      if call.method == "upload" {
        guard let input = args["bytes"] as? FlutterStandardTypedData, !input.data.isEmpty, input.data.count <= maxBytes else { throw failure("备份大小无效") }
        try manager.createDirectory(at: dir, withIntermediateDirectories: true)
        coordinator.coordinate(writingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
          do { try input.data.write(to: coordinatedURL, options: .withoutOverwriting) }
          catch { operationError = error }
        }
        if let error = coordinationError { throw error }
        if let error = operationError { throw error }
        return nil
      }
      if manager.isUbiquitousItem(at: url) {
        let values = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
        if values.ubiquitousItemDownloadingStatus == .notDownloaded {
          try manager.startDownloadingUbiquitousItem(at: url)
          throw failure("iCloud 正在下载文件，请稍后重试。")
        }
      }
      var bytes: Data?
      coordinator.coordinate(readingItemAt: url, options: .withoutChanges, error: &coordinationError) { coordinatedURL in
        do {
          let values = try coordinatedURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
          guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize, size > 0, size <= maxBytes else { throw failure("备份文件大小或类型无效") }
          let data = try Data(contentsOf: coordinatedURL)
          guard data.count == size else { throw failure("备份文件已变化") }
          bytes = data
        } catch { operationError = error }
      }
      if let error = coordinationError { throw error }
        if let error = operationError { throw error }
      guard let bytes = bytes else { throw failure("无法读取 iCloud 备份") }
      return FlutterStandardTypedData(bytes: bytes)
    default: return FlutterMethodNotImplemented
    }
  }
}
