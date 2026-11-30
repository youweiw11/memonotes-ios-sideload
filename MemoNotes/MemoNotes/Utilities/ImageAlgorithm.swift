import Foundation
import UIKit
import CoreGraphics

enum ImageAlgorithm {
    static let maxSourcePixel = 2400

    static func resize(_ image: UIImage, maxSide: Int = maxSourcePixel) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > CGFloat(maxSide), longest > 0 else { return image }
        let scale = CGFloat(maxSide) / longest
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    static func rgba(from image: UIImage) -> (data: [UInt8], width: Int, height: Int)? {
        // 部分图片（如带方向信息的 HEIC、P3 色域）cgImage 为空或已解码像素异常，
        // 先用渲染器重绘成标准的 RGB UIImage，确保拿到稳定的 cgImage。
        let normalized: UIImage
        if let cg = image.cgImage, cg.width > 0, cg.height > 0 {
            normalized = image
        } else {
            let size = image.size
            guard size.width > 0, size.height > 0 else { return nil }
            normalized = UIGraphicsImageRenderer(size: size).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }

        guard let cg = normalized.cgImage else { return nil }
        let width = cg.width
        let height = cg.height
        guard width > 0, height > 0 else { return nil }

        var data = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (data, width, height)
    }

    static func image(from data: [UInt8], width: Int, height: Int) -> UIImage? {
        var pixels = data
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let cgImage: CGImage? = pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            guard let context = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else { return nil }
            return context.makeImage()
        }
        guard let cgImage else { return nil }
        return UIImage(cgImage: cgImage)
    }

    static func process(
        data: inout [UInt8],
        width: Int,
        height: Int,
        removeShadow: Bool,
        blackWhite: Bool,
        targetLevel: Int = 238
    ) -> Int {
        let count = width * height
        var gray = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let offset = i * 4
            let r = Float(data[offset])
            let g = Float(data[offset + 1])
            let b = Float(data[offset + 2])
            gray[i] = 0.299 * r + 0.587 * g + 0.114 * b
        }

        let background = removeShadow ? estimateBackground(gray, width: width, height: height) : nil
        let target = Float(min(max(targetLevel, 128), 255))
        var corrected = [Float](repeating: 0, count: count)
        for i in 0..<count {
            if let background {
                corrected[i] = min(255, max(0, gray[i] * target / max(background[i], 1)))
            } else {
                corrected[i] = gray[i]
            }
        }

        let threshold = blackWhite ? otsuThreshold(corrected) : 0
        for i in 0..<count {
            let value: UInt8
            if blackWhite {
                value = corrected[i] >= Float(threshold) ? 255 : 0
            } else {
                value = UInt8(min(255, max(0, corrected[i].rounded())))
            }
            let offset = i * 4
            data[offset] = value
            data[offset + 1] = value
            data[offset + 2] = value
            data[offset + 3] = 255
        }
        return threshold
    }

    static func estimateBackground(_ gray: [Float], width: Int, height: Int) -> [Float] {
        let grid = max(2, min(48, width / 8))
        let cellWidth = max(1, width / grid)
        let cellHeight = max(1, height / grid)
        var samples = [Float](repeating: 255, count: grid * grid)

        for gy in 0..<grid {
            for gx in 0..<grid {
                var values: [Float] = []
                let yStart = gy * cellHeight
                let yEnd = min((gy + 1) * cellHeight, height)
                let xStart = gx * cellWidth
                let xEnd = min((gx + 1) * cellWidth, width)
                for y in yStart..<yEnd {
                    for x in xStart..<xEnd {
                        values.append(gray[y * width + x])
                    }
                }
                guard !values.isEmpty else { continue }
                values.sort()
                let median = values[values.count / 2]
                let cleaned = values.filter { $0 >= median - 40 }
                let source = cleaned.isEmpty ? values : cleaned
                let index = min(source.count - 1, max(0, Int(Double(source.count) * 0.25)))
                samples[gy * grid + gx] = source[index]
            }
        }

        var result = [Float](repeating: 255, count: width * height)
        for y in 0..<height {
            let fy = Float(y) / Float(max(height - 1, 1)) * Float(grid - 1)
            let gy = Int(fy)
            let gy2 = min(gy + 1, grid - 1)
            let dy = fy - Float(gy)
            for x in 0..<width {
                let fx = Float(x) / Float(max(width - 1, 1)) * Float(grid - 1)
                let gx = Int(fx)
                let gx2 = min(gx + 1, grid - 1)
                let dx = fx - Float(gx)

                let top = samples[gy * grid + gx] * (1 - dx) + samples[gy * grid + gx2] * dx
                let bottom = samples[gy2 * grid + gx] * (1 - dx) + samples[gy2 * grid + gx2] * dx
                result[y * width + x] = top * (1 - dy) + bottom * dy
            }
        }
        return result
    }

    static func otsuThreshold(_ values: [Float]) -> Int {
        var histogram = [Int](repeating: 0, count: 256)
        for value in values {
            let index = Int(min(255, max(0, value.rounded())))
            histogram[index] += 1
        }

        let total = values.count
        guard total > 0 else { return 0 }
        var sum = 0.0
        for i in 0..<256 {
            sum += Double(i * histogram[i])
        }

        var sumBackground = 0.0
        var weightBackground = 0
        var best = 0
        var bestVariance = -1.0
        var found = false

        for t in 0..<256 {
            weightBackground += histogram[t]
            if weightBackground == 0 { continue }
            let weightForeground = total - weightBackground
            if weightForeground == 0 { break }
            sumBackground += Double(t * histogram[t])
            let meanBackground = sumBackground / Double(weightBackground)
            let meanForeground = (sum - sumBackground) / Double(weightForeground)
            let variance = Double(weightBackground) * Double(weightForeground) * (meanBackground - meanForeground) * (meanBackground - meanForeground)
            if variance >= bestVariance {
                bestVariance = variance
                best = t
                found = true
            }
        }
        return found ? best : 255
    }
}
