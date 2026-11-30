import SwiftUI

struct DiceView: View {
    @StateObject private var detector = ShakeDetector()

    @State private var dice = [3, 5]
    @State private var rolling = false
    @State private var listening = false
    @State private var rollCount = 0
    @State private var resultText = "点按开始，或摇一摇手机"
    @State private var sensorError = ""

    private let rollTimer = Timer.publish(every: 0.09, on: .main, in: .common).autoconnect()
    private let upColor = Color(red: 0.85, green: 0.16, blue: 0.18)

    var body: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("SHAKE TO ROLL")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("摇一摇")
                    .font(.largeTitle.weight(.bold))
                Text("晃动手机开始滚动，停下后显示点数。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 28) {
                PipDice(value: dice[0], rolling: rolling)
                PipDice(value: dice[1], rolling: rolling)
            }
            .padding(.vertical, 12)

            VStack(spacing: 8) {
                Text("\(dice[0]) + \(dice[1]) = \(dice[0] + dice[1])")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(dice[0] == dice[1] ? upColor : .primary)
                if dice[0] == dice[1] && !rolling {
                    Text("豹子！")
                        .font(.headline)
                        .foregroundStyle(upColor)
                }
                Text(resultText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("已摇 \(rollCount) 次 · \(listening ? "监听中" : "未监听")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !sensorError.isEmpty {
                Text(sensorError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                Button {
                    if listening {
                        stopListening()
                        resultText = "已停止"
                    } else {
                        startListening()
                    }
                } label: {
                    Label(listening ? "停止摇动" : "开始摇动", systemImage: listening ? "stop.circle" : "play.circle")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    finishRoll()
                } label: {
                    Label("手动摇一次", systemImage: "dice")
                }
                .buttonStyle(.bordered)
            }

            Spacer(minLength: 0)
        }
        .padding(24)
        .navigationTitle("摇一摇")
        .onReceive(rollTimer) { _ in
            if rolling {
                dice = [Int.random(in: 1...6), Int.random(in: 1...6)]
            }
        }
        .onReceive(detector.$isShaking) { shaking in
            if shaking && listening {
                finishRoll()
            }
        }
        .onDisappear {
            stopListening()
        }
    }

    private func startListening() {
        guard detector.isAvailable else {
            sensorError = "此设备不支持加速度传感器，请用「手动摇一次」。"
            return
        }
        sensorError = ""
        detector.start()
        listening = true
        rolling = true
        resultText = "摇动手机…"
    }

    private func stopListening() {
        detector.stop()
        listening = false
        rolling = false
    }

    private func finishRoll() {
        let first = Int.random(in: 1...6)
        let second = Int.random(in: 1...6)
        dice = [first, second]
        rollCount += 1
        resultText = first == second ? "豹子！" : "摇出了 \(first + second) 点"
        stopListening()
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

private struct PipDice: View {
    let value: Int
    let rolling: Bool

    private let pips: [Int: [Int]] = [
        1: [4],
        2: [0, 8],
        3: [0, 4, 8],
        4: [0, 2, 6, 8],
        5: [0, 2, 4, 6, 8],
        6: [0, 2, 3, 5, 6, 8]
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(14), spacing: 6), count: 3), spacing: 6) {
            ForEach(0..<9, id: \.self) { index in
                Circle()
                    .fill((pips[value] ?? []).contains(index) ? Color.primary : Color.clear)
                    .frame(width: 14, height: 14)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .rotationEffect(.degrees(rolling ? 360 : 0))
        .animation(rolling ? .linear(duration: 0.6).repeatForever(autoreverses: false) : .default, value: rolling)
    }
}
