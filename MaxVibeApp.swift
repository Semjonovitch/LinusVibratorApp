// MaxVibeApp.swift
// Lässt die Taptic Engine des iPhones dauerhaft mit maximaler Intensität (1.0) laufen.
// Einfügen in ein neues Xcode-Projekt (iOS App, SwiftUI) und dort die generierten
// Dateien <Name>App.swift und ContentView.swift durch diese eine Datei ersetzen.

import SwiftUI
import CoreHaptics
import UIKit

@main
struct MaxVibeApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

// MARK: - Haptik-Steuerung

final class HapticController: ObservableObject {
    @Published var isRunning = false
    /// 0.0 = tiefes, dumpfes Brummen, 1.0 = hart und knackig
    @Published var sharpness: Float = 0.0 {
        didSet { if isRunning { restart() } }
    }

    let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?

    init() { setupEngine() }

    private func setupEngine() {
        guard supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true          // nur Vibration, kein Audio -> weniger Latenz
            engine.isAutoShutdownEnabled = false    // Engine nicht automatisch schlafen legen

            // Falls iOS die Engine zurücksetzt (z. B. nach Anruf), neu starten
            engine.resetHandler = { [weak self] in
                guard let self else { return }
                try? self.engine?.start()
                if self.isRunning { self.startPattern() }
            }
            engine.stoppedHandler = { [weak self] _ in
                DispatchQueue.main.async { self?.isRunning = false }
            }

            try engine.start()
            self.engine = engine
        } catch {
            print("Haptik-Engine Fehler: \(error)")
        }
    }

    func toggle() {
        isRunning ? stop() : start()
    }

    func start() {
        guard supportsHaptics else { return }
        try? engine?.start()
        startPattern()
        isRunning = true
        UIApplication.shared.isIdleTimerDisabled = true   // Bildschirm bleibt an
    }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
        isRunning = false
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func restart() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        startPattern()
    }

    private func startPattern() {
        guard let engine else { return }
        do {
            // Ein durchgehendes Event mit maximaler Intensität.
            // 30 s ist das Maximum für ein einzelnes kontinuierliches Event,
            // deshalb läuft es per Loop endlos weiter.
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                ],
                relativeTime: 0,
                duration: 30
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makeAdvancedPlayer(with: pattern)
            player.loopEnabled = true
            try player.start(atTime: CHHapticTimeImmediate)
            self.player = player
        } catch {
            print("Pattern Fehler: \(error)")
        }
    }
}

// MARK: - Oberfläche

struct ContentView: View {
    @StateObject private var haptics = HapticController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 40) {
            Text("MaxVibe")
                .font(.largeTitle.bold())

            if !haptics.supportsHaptics {
                Text("Dieses Gerät unterstützt Core Haptics nicht.")
                    .foregroundStyle(.red)
            }

            Button(action: haptics.toggle) {
                Text(haptics.isRunning ? "STOP" : "START")
                    .font(.system(size: 44, weight: .heavy))
                    .frame(width: 220, height: 220)
                    .background(haptics.isRunning ? Color.red : Color.green)
                    .foregroundStyle(.white)
                    .clipShape(Circle())
            }
            .disabled(!haptics.supportsHaptics)

            VStack(alignment: .leading, spacing: 8) {
                Text("Charakter: \(haptics.sharpness < 0.5 ? "tief / brummig" : "hart / knackig")")
                    .font(.headline)
                Slider(value: $haptics.sharpness, in: 0...1)
                Text("Intensität ist immer auf Maximum (1.0).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)
        }
        .padding()
        .onChange(of: scenePhase) { _, phase in
            // iOS stoppt Haptik im Hintergrund sowieso – sauber beenden
            if phase != .active { haptics.stop() }
        }
    }
}
