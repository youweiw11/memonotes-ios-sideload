import Foundation
import UIKit

enum ImageFileStore {
    private static var directory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = documents.appendingPathComponent("Images", isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    static func save(_ data: Data, ext: String = "jpg") -> String? {
        let name = "img_\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(6)).\(ext)"
        let url = directory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            print("保存图片失败: \(error.localizedDescription)")
            return nil
        }
    }

    static func save(image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        return save(data, ext: "jpg")
    }

    static func url(for name: String?) -> URL? {
        guard let name, !name.isEmpty else { return nil }
        return directory.appendingPathComponent(name)
    }

    static func image(for name: String?) -> UIImage? {
        guard let url = url(for: name) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    static func remove(_ name: String?) {
        guard let name, !name.isEmpty else { return }
        let url = directory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: url)
    }

    static func removeAll(_ names: [String]) {
        names.forEach { remove($0) }
    }
}
