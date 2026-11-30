import Foundation
import CoreMotion
import SwiftUI

final class ShakeDetector: ObservableObject {
    @Published private(set) var isShaking = false

    private let motionManager = CMMotionManager()
    private let threshold: Double = 1.2
    private let quietInterval: TimeInterval = 0.7
    private var lastAcceleration: CMAcceleration?
    private var lastShakeAt = Date.distantPast

    var isAvailable: Bool { motionManager.isAccelerometerAvailable }

    func start() {
        guard motionManager.isAccelerometerAvailable else { return }
        lastAcceleration = nil
        lastShakeAt = .distantPast
        isShaking = false
        motionManager.accelerometerUpdateInterval = 0.05
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let acceleration = data?.acceleration else { return }
            self.handle(acceleration)
        }
    }

    func stop() {
        motionManager.stopAccelerometerUpdates()
        isShaking = false
    }

    private func handle(_ acceleration: CMAcceleration) {
        defer { lastAcceleration = acceleration }
        guard let last = lastAcceleration else { return }

        let dx = acceleration.x - last.x
        let dy = acceleration.y - last.y
        let dz = acceleration.z - last.z
        let impact = sqrt(dx * dx + dy * dy + dz * dz)
        let now = Date()

        if impact >= threshold {
            lastShakeAt = now
            if !isShaking { isShaking = true }
        } else if isShaking && now.timeIntervalSince(lastShakeAt) > quietInterval {
            isShaking = false
        }
    }
}
