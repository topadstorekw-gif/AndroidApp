import UIKit
import UserNotifications

/// صور الإشعارات على الآيفون: المتجر يرسل رابط الصورة في fcm_options.image (مع mutable-content)،
/// وهذا الجزء ينزّل الصورة لحظة وصول الإشعار ويرفقها به. الصور تتحول إلى JPEG (الآيفون لا يقبل WebP كمرفق).
class NotificationService: UNNotificationServiceExtension {
  private var contentHandler: ((UNNotificationContent) -> Void)?
  private var bestAttempt: UNMutableNotificationContent?

  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    self.contentHandler = contentHandler
    let content = (request.content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
    bestAttempt = content

    let options = request.content.userInfo["fcm_options"] as? [String: Any]
    guard let link = options?["image"] as? String, let url = URL(string: link) else {
      contentHandler(content)
      return
    }

    URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
      defer { self?.finish() }
      guard let data = data, let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.9) else { return }
      let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
      do {
        try jpeg.write(to: file)
        let attachment = try UNNotificationAttachment(identifier: "image", url: file, options: nil)
        content.attachments = [attachment]
      } catch {}
    }.resume()
  }

  override func serviceExtensionTimeWillExpire() {
    finish()
  }

  private func finish() {
    guard let handler = contentHandler, let content = bestAttempt else { return }
    contentHandler = nil
    handler(content)
  }
}
