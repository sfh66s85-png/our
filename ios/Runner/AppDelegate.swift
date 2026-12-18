import Flutter
import UIKit
import UserNotifications
import UniformTypeIdentifiers
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pickerResult: FlutterResult?
  private let appGroup = "group.com.haff77ourteam"
  private let reminderPrefix = "ourteam-shift-"

  override func application(_ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "ourteam/native", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(FlutterError(code:"UNAVAILABLE",message:nil,details:nil)); return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "requestNotificationPermission":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert,.sound,.badge]) { allowed, _ in
          DispatchQueue.main.async { result(allowed) }
        }
      case "sync":
        self.sync(args, result)
      case "exportDirectory":
        result(URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("ourteam_exports").path)
      case "shareFile":
        guard let path = args["path"] as? String,
              FileManager.default.fileExists(atPath: path),
              URL(fileURLWithPath:path).standardizedFileURL.path.hasPrefix(URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("ourteam_exports").standardizedFileURL.path + "/"),
              let vc = self.topController() else {
          result(FlutterError(code:"SHARE",message:"File or presenter unavailable",details:nil)); return
        }
        let controller = UIActivityViewController(activityItems:[URL(fileURLWithPath:path)],applicationActivities:nil)
        controller.popoverPresentationController?.sourceView = vc.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: vc.view.bounds.midX,y: vc.view.bounds.midY,width:1,height:1)
        vc.present(controller, animated:true) { result(nil) }
      case "pickBackup":
        guard self.pickerResult == nil, let vc = self.topController() else {
          result(FlutterError(code:"PICKER",message:"Picker unavailable",details:nil)); return
        }
        self.pickerResult = result
        let picker = UIDocumentPickerViewController(forOpeningContentTypes:[.json,.plainText,.data],asCopy:true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        vc.present(picker, animated:true)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.filter { $0.activationState == .foregroundActive }.flatMap { $0.windows }.first { $0.isKeyWindow }
      ?? scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
    var vc = window?.rootViewController
    while let presented = vc?.presentedViewController { vc = presented }
    return vc
  }

  private func sync(_ args: [String:Any], _ result: @escaping FlutterResult) {
    if let raw = args["widget"] as? String {
      UserDefaults(suiteName:appGroup)?.set(raw,forKey:"widgetSchedule")
      WidgetCenter.shared.reloadAllTimelines()
    }
    let enabled = args["enabled"] as? Bool ?? false
    let raw = args["reminders"] as? String ?? "[]"
    let plan = (try? JSONSerialization.jsonObject(with:Data(raw.utf8))) as? [[String: Any]] ?? []
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { requests in
      center.removePendingNotificationRequests(withIdentifiers:requests.map{$0.identifier}.filter{$0.hasPrefix(self.reminderPrefix)})
      guard enabled else { DispatchQueue.main.async { result(nil) }; return }
      center.getNotificationSettings { settings in
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
          DispatchQueue.main.async { result(nil) }; return
        }
        let group = DispatchGroup()
        for item in plan.prefix(56) {
          guard let ms = item["timeMs"] as? NSNumber, let id = item["id"] as? String,
                let title = item["title"] as? String, let body = item["body"] as? String else { continue }
          let seconds = ms.doubleValue / 1000 - Date().timeIntervalSince1970
          guard seconds > 1 else { continue }
          let content = UNMutableNotificationContent()
          content.title = title; content.body = body; content.sound = .default
          group.enter()
          center.add(UNNotificationRequest(identifier:self.reminderPrefix+id,content:content,
            trigger:UNTimeIntervalNotificationTrigger(timeInterval:seconds,repeats:false))) { _ in group.leave() }
        }
        group.notify(queue:.main) { result(nil) }
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pickerResult?(nil); pickerResult = nil
  }
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let callback = pickerResult; pickerResult = nil
    guard let url = urls.first else { callback?(nil); return }
    let accessed = url.startAccessingSecurityScopedResource()
    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
    do {
      let fileSize = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
      guard fileSize <= 8*1024*1024 else { throw NSError(domain:"OurTeam",code:1,userInfo:[NSLocalizedDescriptionKey:"Backup too large"]) }
      let data = try Data(contentsOf:url)
      guard data.count <= 8*1024*1024, let str = String(data:data,encoding:.utf8) else {
        throw NSError(domain:"OurTeam",code:2,userInfo:[NSLocalizedDescriptionKey:"Invalid backup"])
      }
      callback?(str)
    } catch { callback?(FlutterError(code:"BACKUP_READ",message:error.localizedDescription,details:nil)) }
  }
}
