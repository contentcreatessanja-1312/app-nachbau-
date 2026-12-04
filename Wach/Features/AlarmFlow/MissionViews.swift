import AVFoundation
import CoreMotion
import SwiftUI
import UIKit
import Vision
import WachCore

// MARK: - Rechnen

/// Mission „Rechnen“: Aufgabe, Eingabefeld, eigenes Tastenfeld (Spec 7).
/// Alternative: drei große Antwortfelder zum Antippen.
struct MathMissionView: View {
    @ObservedObject var model: WakeFlowModel
    @State private var problem: MathProblem
    @State private var input = ""
    @State private var choices: [Int] = []

    init(model: WakeFlowModel) {
        self.model = model
        _problem = State(initialValue: MathProblem.make(model.useAlternative ? model.difficulty.easier : model.difficulty))
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(problem.text + " =")
                .font(.system(size: 52, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.wachText)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityLabel(tr("Aufgabe: \(problem.spokenText)", "Problem: \(spokenEnglish)"))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mathProblem")

            if model.useAlternative {
                VStack(spacing: 12) {
                    ForEach(choices, id: \.self) { choice in
                        Button {
                            answer(String(choice))
                        } label: {
                            Text("\(choice)")
                                .font(.system(size: 34, weight: .bold).monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .foregroundStyle(Color.wachText)
                                .background(RoundedRectangle(cornerRadius: 20).fill(Color.wachCardLight))
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .onAppear { makeChoices() }
            } else {
                AnswerField(text: input, isError: model.feedback?.isError == true && input.isEmpty,
                            errorCount: model.errorCount)
                NumberPad(canSubmit: !input.isEmpty) { digit in
                    guard input.count < MathProblem.maxAnswerDigits else { return }
                    if input == "0" { input = "" }
                    input += String(digit)
                    model.userInteracted()
                } onDelete: {
                    if !input.isEmpty { input.removeLast() }
                } onSubmit: {
                    answer(input)
                    input = ""
                }
            }
        }
    }

    private var spokenEnglish: String {
        let op: String
        switch problem.operation {
        case .add: op = "plus"
        case .subtract: op = "minus"
        case .multiply: op = "times"
        }
        return "\(problem.lhs) \(op) \(problem.rhs)"
    }

    private func answer(_ value: String) {
        if problem.isCorrect(value) {
            model.reportSuccess()
        } else {
            model.reportFailure(tr("Nicht ganz. Rechne noch einmal.", "Not quite. Try again."))
        }
    }

    private func makeChoices() {
        var set: Set<Int> = [problem.answer]
        let offsets = [-10, -2, -1, 1, 2, 10].shuffled()
        for offset in offsets where set.count < 3 {
            let candidate = problem.answer + offset
            if candidate >= 0 { set.insert(candidate) }
        }
        choices = Array(set).shuffled()
    }
}

struct AnswerField: View {
    let text: String
    let isError: Bool
    let errorCount: Int
    var placeholder = "?"

    var body: some View {
        Text(text.isEmpty ? placeholder : text)
            .font(.system(size: 40, weight: .bold).monospacedDigit())
            .foregroundStyle(text.isEmpty ? Color.wachTextSecondary : Color.wachText)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCard))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(isError ? Color.wachError : Color.wachDivider, lineWidth: 2))
            .modifier(ShakeEffect(animatableData: CGFloat(errorCount)))
            .animation(.default, value: errorCount)
            .accessibilityLabel(text.isEmpty ? tr("Antwort, leer", "Answer, empty") : tr("Antwort: \(text)", "Answer: \(text)"))
            .accessibilityIdentifier("answerField")
    }
}

/// Großes Zahlenfeld: 1–9, Löschen, 0, Bestätigen.
struct NumberPad: View {
    let canSubmit: Bool
    let onDigit: (Int) -> Void
    let onDelete: () -> Void
    let onSubmit: () -> Void

    private let rows = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
    private let keyHaptics = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { digit in
                        key(Text("\(digit)"), label: "\(digit)") { onDigit(digit) }
                    }
                }
            }
            HStack(spacing: 10) {
                key(Image(systemName: "delete.left"), label: tr("Löschen", "Delete"), action: onDelete)
                key(Text("0"), label: "0") { onDigit(0) }
                Button(action: onSubmit) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 26, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .foregroundStyle(Color.wachOnPrimary)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachPrimary.opacity(canSubmit ? 1 : 0.35)))
                }
                .buttonStyle(PressableStyle())
                .disabled(!canSubmit)
                .accessibilityLabel(tr("Antwort prüfen", "Check answer"))
                .accessibilityIdentifier("submitAnswer")
            }
        }
    }

    private func key<Label: View>(_ content: Label, label: String, action: @escaping () -> Void) -> some View {
        Button {
            keyHaptics.impactOccurred()
            action()
        } label: {
            content
                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 58)
                .foregroundStyle(Color.wachText)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCardLight))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier("key_\(label)")
    }
}

/// Kurzes Schütteln bei falscher Antwort (nicht bei „Bewegung reduzieren“).
struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard !UIAccessibility.isReduceMotionEnabled else { return ProjectionTransform(.identity) }
        return ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}

// MARK: - Fortschrittsring und Tipp-Alternative

struct ProgressRing: View {
    let progress: Double
    let label: String

    var body: some View {
        ZStack {
            Circle().stroke(Color.wachDivider, lineWidth: 14)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.wachPrimary, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.2), value: progress)
            Text(label)
                .font(.system(size: 44, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.wachText)
        }
        .frame(width: 200, height: 200)
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}

/// Barrierefreie Alternative: mehrmals auf einen großen Button tippen.
struct TapAlternativeView: View {
    @ObservedObject var model: WakeFlowModel
    let instruction: String
    var target = ShakeCounter.alternativeTarget
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 20) {
            Text(instruction)
                .font(WachFont.body)
                .foregroundStyle(Color.wachTextSecondary)
                .multilineTextAlignment(.center)
            Button {
                taps += 1
                model.userInteracted()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                if taps >= target { model.reportSuccess() }
            } label: {
                VStack(spacing: 8) {
                    Text("\(min(taps, target)) / \(target)")
                        .font(.system(size: 48, weight: .bold).monospacedDigit())
                    Text(tr("Tippen", "Tap")).font(WachFont.bodyStrong)
                }
                .frame(maxWidth: .infinity, minHeight: 220)
                .foregroundStyle(Color.wachOnPrimary)
                .background(RoundedRectangle(cornerRadius: 32).fill(Color.wachPrimary))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(tr("Tippen, \(taps) von \(target)", "Tap, \(taps) of \(target)"))
        }
    }
}

// MARK: - Schütteln

/// Mission „Schütteln“: 30-mal (leicht: 20-mal). Haptik alle 10 Bewegungen.
struct ShakeMissionView: View {
    @ObservedObject var model: WakeFlowModel
    @StateObject private var motion = MotionReader()
    @State private var counter = ShakeCounter()

    private var target: Int { model.difficulty == .easy ? 20 : ShakeCounter.target }

    var body: some View {
        if model.useAlternative {
            TapAlternativeView(model: model,
                               instruction: tr("Tippe 10-mal auf den großen Button.", "Tap the big button 10 times."))
        } else {
            VStack(spacing: 20) {
                Text(tr("Schüttle dein iPhone \(target)-mal.", "Shake your iPhone \(target) times."))
                    .font(WachFont.sectionTitle)
                    .foregroundStyle(Color.wachText)
                    .multilineTextAlignment(.center)
                ProgressRing(progress: Double(counter.count) / Double(target), label: "\(min(counter.count, target))")
            }
            .onAppear {
                guard motion.isAvailable else { model.switchToAlternative(); return }
                motion.start { x, y, z, t in
                    if counter.add(x: x, y: y, z: z, at: t) {
                        model.userInteracted()
                        if counter.count % 10 == 0 { UINotificationFeedbackGenerator().notificationOccurred(.success) }
                        if counter.count >= target { motion.stop(); model.reportSuccess() }
                    }
                }
            }
            .onDisappear { motion.stop() }
        }
    }
}

/// Liest Beschleunigung ohne Schwerkraft (Gerätebewegung). Braucht keine Berechtigung.
@MainActor
final class MotionReader: ObservableObject {
    private let manager = CMMotionManager()
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func start(_ handler: @escaping (Double, Double, Double, TimeInterval) -> Void) {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 50
        manager.startDeviceMotionUpdates(to: .main) { data, _ in
            guard let data else { return }
            let a = data.userAcceleration
            handler(a.x, a.y, a.z, data.timestamp)
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

// MARK: - Memory

/// Mission „Memory“: 6 Karten, 3 Paare, 90 Sekunden. Alternative und „leicht“: 4 Karten.
struct MemoryMissionView: View {
    @ObservedObject var model: WakeFlowModel
    @State private var game: MemoryGame

    init(model: WakeFlowModel) {
        self.model = model
        _game = State(initialValue: MemoryGame(pairs: model.useAlternative || model.difficulty == .easy ? 2 : 3))
    }

    var body: some View {
        VStack(spacing: 18) {
            Text(tr("Finde alle Paare.", "Find all pairs."))
                .font(WachFont.sectionTitle)
                .foregroundStyle(Color.wachText)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: game.cards.count == 4 ? 2 : 3)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(game.cards) { card in
                    Button {
                        flip(card.id)
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(card.isFaceUp || card.isMatched ? Color.wachCardLight : Color.wachPrimary.opacity(0.9))
                            if card.isFaceUp || card.isMatched {
                                Image(systemName: card.symbol)
                                    .font(.system(size: 40, weight: .bold))
                                    .foregroundStyle(card.isMatched ? Color.wachSuccess : Color.wachText)
                            } else {
                                Image(systemName: "questionmark")
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundStyle(Color.wachOnPrimary)
                            }
                        }
                        .frame(height: 110)
                        .rotation3DEffect(.degrees(card.isFaceUp || card.isMatched ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        .animation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.25), value: card.isFaceUp)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(cardLabel(card))
                }
            }
        }
    }

    private func cardLabel(_ card: MemoryGame.Card) -> String {
        let index = (game.cards.firstIndex(of: card) ?? 0) + 1
        if card.isMatched { return tr("Karte \(index), gefunden: \(card.symbol)", "Card \(index), matched: \(card.symbol)") }
        if card.isFaceUp { return tr("Karte \(index), offen: \(card.symbol)", "Card \(index), open: \(card.symbol)") }
        return tr("Karte \(index), verdeckt", "Card \(index), face down")
    }

    private func flip(_ id: Int) {
        model.userInteracted()
        switch game.flip(id) {
        case .match:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if game.isDone { model.reportSuccess() }
        case .mismatch:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            Task {
                try? await Task.sleep(for: .milliseconds(800))
                game.hideMismatch()
            }
        default:
            break
        }
    }
}

// MARK: - Foto, Zahnbürste, Licht

/// Foto-Missionen mit lokaler Analyse. Kein Upload, Fotos werden nicht gespeichert.
struct PhotoMissionView: View {
    @ObservedObject var model: WakeFlowModel
    let task: PhotoTask
    @State private var showCamera = false
    @State private var isAnalyzing = false
    @State private var askConfirmation = false
    @State private var holdProgress: CGFloat = 0

    var body: some View {
        if model.useAlternative && task == .light {
            lightHoldAlternative
        } else {
            VStack(spacing: 20) {
                Image(systemName: icon)
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(Color.wachPrimary)
                Text(instruction)
                    .font(WachFont.sectionTitle)
                    .foregroundStyle(Color.wachText)
                    .multilineTextAlignment(.center)
                Text(tr("Das Foto wird nur auf deinem iPhone geprüft und nicht gespeichert.",
                        "The photo is checked on your iPhone only and is not saved."))
                    .font(WachFont.caption)
                    .foregroundStyle(Color.wachTextSecondary)
                    .multilineTextAlignment(.center)
                PrimaryButton(title: isAnalyzing ? tr("Wird geprüft …", "Checking …") : tr("Kamera öffnen", "Open camera"),
                              systemImage: "camera.fill", isEnabled: !isAnalyzing) {
                    openCamera()
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image, metadata in
                    showCamera = false
                    if let image { analyze(image, metadata: metadata) }
                }
                .ignoresSafeArea()
            }
            .alert(confirmTitle, isPresented: $askConfirmation) {
                Button(tr("Ja", "Yes")) { model.reportSuccess() }
                Button(tr("Neues Foto", "New photo"), role: .cancel) {}
            } message: {
                Text(tr("Wir sind nicht ganz sicher. Bestätige selbst.", "We're not quite sure. Please confirm."))
            }
        }
    }

    private var icon: String {
        switch task {
        case .somethingGreen: return "leaf.fill"
        case .toothbrush: return "mouth.fill"
        case .light: return "lightbulb.fill"
        }
    }

    private var instruction: String {
        switch task {
        case .somethingGreen: return tr("Fotografiere etwas Grünes.", "Take a photo of something green.")
        case .toothbrush: return tr("Fotografiere deine Zahnbürste.", "Take a photo of your toothbrush.")
        case .light: return tr("Mach das Licht an und fotografiere den Raum.", "Turn on the lights and take a photo of the room.")
        }
    }

    private var confirmTitle: String {
        switch task {
        case .somethingGreen: return tr("Ist etwas Grünes auf dem Foto?", "Is there something green in the photo?")
        case .toothbrush: return tr("Ist deine Zahnbürste auf dem Foto?", "Is your toothbrush in the photo?")
        case .light: return tr("Ist das Licht an?", "Are the lights on?")
        }
    }

    private var lightHoldAlternative: some View {
        VStack(spacing: 20) {
            Text(tr("Mach das Licht an. Halte dann den Button 10 Sekunden.",
                    "Turn on the lights. Then hold the button for 10 seconds."))
                .font(WachFont.sectionTitle)
                .foregroundStyle(Color.wachText)
                .multilineTextAlignment(.center)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 32).fill(Color.wachCardLight)
                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: 32).fill(Color.wachPrimary).frame(width: geo.size.width * holdProgress)
                }
                Text(tr("Halten", "Hold"))
                    .font(WachFont.sectionTitle)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Color.wachText)
            }
            .frame(height: 160)
            .clipShape(RoundedRectangle(cornerRadius: 32))
            .onLongPressGesture(minimumDuration: 10, maximumDistance: 60) {
                model.reportSuccess()
            } onPressingChanged: { pressing in
                model.userInteracted()
                withAnimation(pressing ? .linear(duration: 10) : .easeOut(duration: 0.2)) { holdProgress = pressing ? 1 : 0 }
            }
            .accessibilityElement()
            .accessibilityLabel(tr("Halten, 10 Sekunden", "Hold for 10 seconds"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.reportSuccess() }
        }
    }

    private func openCamera() {
        model.userInteracted()
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { model.fallBackToMath(); return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { showCamera = true } else { model.fallBackToMath() }
                }
            }
        default:
            // Kamera verweigert: Fallback auf Rechnen (Spec 7).
            model.fallBackToMath()
        }
    }

    private func analyze(_ image: UIImage, metadata: [String: Any]?) {
        isAnalyzing = true
        let task = self.task
        Task.detached(priority: .userInitiated) {
            let analysis = PhotoAnalyzer.analyze(image)
            var labels: [String: Double] = [:]
            if task == .toothbrush { labels = PhotoAnalyzer.labels(image) }
            var verdict = task.evaluate(analysis, labels: labels)
            if task == .light, let lux = PhotoAnalyzer.estimatedLux(metadata), lux >= 300 { verdict = .passed }
            await MainActor.run {
                isAnalyzing = false
                switch verdict {
                case .passed: model.reportSuccess()
                case .askUser: askConfirmation = true
                case .failed: model.reportFailure(failureText)
                }
            }
        }
    }

    private var failureText: String {
        switch task {
        case .somethingGreen: return tr("Darauf ist nichts Grünes zu erkennen. Versuch es noch einmal.",
                                        "We can't see anything green. Try again.")
        case .toothbrush: return tr("Keine Zahnbürste erkannt. Versuch es noch einmal.", "No toothbrush found. Try again.")
        case .light: return tr("Das ist noch zu dunkel. Mach das Licht an.", "Still too dark. Turn on the lights.")
        }
    }
}

enum PhotoAnalyzer {
    /// Verkleinert auf 64 × 64 Pixel und berechnet Farbe und Helligkeit.
    static func analyze(_ image: UIImage) -> PhotoAnalysis {
        let size = 64
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        guard let cgImage = image.cgImage,
              let context = CGContext(data: &pixels, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return PhotoAnalysis(greenFraction: 0, meanLuminance: 0, brightPixelFraction: 0, contrast: 0)
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
        return PhotoAnalysis.analyze(pixels: pixels, bytesPerPixel: 4)
    }

    /// Lokale Bildklassifikation (Vision). Liefert Bezeichnung → Sicherheit.
    static func labels(_ image: UIImage) -> [String: Double] {
        guard let cgImage = image.cgImage else { return [:] }
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        guard (try? handler.perform([request])) != nil, let results = request.results else { return [:] }
        var labels: [String: Double] = [:]
        for observation in results where observation.confidence > 0.05 {
            labels[observation.identifier] = Double(observation.confidence)
        }
        return labels
    }

    /// Ungefähre Beleuchtungsstärke aus dem EXIF-Helligkeitswert: Lux ≈ 2,5 · 2^BV.
    static func estimatedLux(_ metadata: [String: Any]?) -> Double? {
        guard let exif = metadata?["{Exif}"] as? [String: Any],
              let brightness = exif["BrightnessValue"] as? Double else { return nil }
        return 2.5 * pow(2, brightness)
    }
}

/// Systemkamera (UIImagePickerController). Liefert Bild und Metadaten.
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?, [String: Any]?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?, [String: Any]?) -> Void
        init(onFinish: @escaping (UIImage?, [String: Any]?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage, info[.mediaMetadata] as? [String: Any])
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil, nil)
        }
    }
}

// MARK: - Bewegungs-Check

/// Mission „Bewegungs-Check“: 20 Schritte (Schrittzähler), sonst 30 Sekunden auf der Stelle treten.
struct StepsMissionView: View {
    @ObservedObject var model: WakeFlowModel
    @StateObject private var motion = MotionReader()
    @State private var pedometer = CMPedometer()
    @State private var steps = 0
    @State private var meter = ActivityMeter()
    @State private var usesPedometer = false

    var body: some View {
        if model.useAlternative {
            TapAlternativeView(model: model,
                               instruction: tr("Tippe 10-mal auf den großen Button.", "Tap the big button 10 times."))
        } else {
            VStack(spacing: 20) {
                Text(usesPedometer
                     ? tr("Geh \(ActivityMeter.stepTarget) Schritte.", "Walk \(ActivityMeter.stepTarget) steps.")
                     : tr("Tritt 30 Sekunden auf der Stelle.", "Step in place for 30 seconds."))
                    .font(WachFont.sectionTitle)
                    .foregroundStyle(Color.wachText)
                    .multilineTextAlignment(.center)
                if usesPedometer {
                    ProgressRing(progress: Double(steps) / Double(ActivityMeter.stepTarget), label: "\(min(steps, ActivityMeter.stepTarget))")
                } else {
                    ProgressRing(progress: meter.progress, label: "\(Int(meter.activeSeconds))s")
                }
                Text(tr("Deine Bewegungsdaten bleiben auf dem iPhone.", "Your motion data stays on your iPhone."))
                    .font(WachFont.caption)
                    .foregroundStyle(Color.wachTextSecondary)
            }
            .onAppear(perform: start)
            .onDisappear {
                pedometer.stopUpdates()
                motion.stop()
            }
        }
    }

    private func start() {
        let status = CMPedometer.authorizationStatus()
        if CMPedometer.isStepCountingAvailable() && status != .denied && status != .restricted {
            usesPedometer = true
            pedometer.startUpdates(from: Date()) { data, error in
                Task { @MainActor in
                    guard error == nil, let data else {
                        usesPedometer = false
                        startMeter()
                        return
                    }
                    steps = data.numberOfSteps.intValue
                    model.userInteracted()
                    if steps >= ActivityMeter.stepTarget {
                        pedometer.stopUpdates()
                        model.reportSuccess()
                    }
                }
            }
        } else {
            startMeter()
        }
    }

    private func startMeter() {
        guard motion.isAvailable else { model.switchToAlternative(); return }
        motion.start { x, y, z, t in
            meter.add(magnitude: (x * x + y * y + z * z).squareRoot(), at: t)
            if meter.isDone {
                motion.stop()
                model.reportSuccess()
            }
        }
    }
}

// MARK: - Code

/// Mission „Code eingeben“: vierstelliger Code, den der Nutzer im Bad oder in der Küche hinterlegt hat.
struct CodeMissionView: View {
    @ObservedObject var model: WakeFlowModel
    let code: String
    @State private var input = ""

    var body: some View {
        VStack(spacing: 14) {
            Text(tr("Gib den Code aus deinem Bad oder deiner Küche ein.", "Enter the code from your bathroom or kitchen."))
                .font(WachFont.sectionTitle)
                .foregroundStyle(Color.wachText)
                .multilineTextAlignment(.center)
            AnswerField(text: String(repeating: "•", count: input.count), isError: model.feedback?.isError == true && input.isEmpty,
                        errorCount: model.errorCount, placeholder: "• • • •")
            NumberPad(canSubmit: input.count == WakeCode.length) { digit in
                guard input.count < WakeCode.length else { return }
                input += String(digit)
                model.userInteracted()
            } onDelete: {
                if !input.isEmpty { input.removeLast() }
            } onSubmit: {
                if input == code {
                    model.reportSuccess()
                } else {
                    model.reportFailure(tr("Falscher Code. Versuch es noch einmal.", "Wrong code. Try again."))
                }
                input = ""
            }
        }
    }
}

// MARK: - Notausstieg

/// Notausstieg: 5 Sekunden halten. Mit VoiceOver: Aktion und Bestätigung.
struct EmergencyExitButton: View {
    let action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var confirm = false

    static let holdDuration: Double = 5

    var body: some View {
        Text(tr("Notausstieg: 5 Sekunden halten", "Emergency exit: hold for 5 seconds"))
            .font(WachFont.caption.weight(.bold))
            .foregroundStyle(Color.wachTextSecondary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(alignment: .leading) {
                GeometryReader { geo in
                    Rectangle().fill(Color.wachError.opacity(0.35)).frame(width: geo.size.width * progress)
                }
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.wachDivider, lineWidth: 1.5))
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: Self.holdDuration, maximumDistance: 50) {
                action()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: Self.holdDuration) : .easeOut(duration: 0.2)) {
                    progress = pressing ? 1 : 0
                }
            }
            .accessibilityElement()
            .accessibilityLabel(tr("Notausstieg", "Emergency exit"))
            .accessibilityHint(tr("Beendet den Alarm ohne Mission.", "Ends the alarm without a mission."))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("emergencyExit")
            .accessibilityAction { confirm = true }
            .alert(tr("Alarm wirklich beenden?", "Really end the alarm?"), isPresented: $confirm) {
                Button(tr("Alarm beenden", "End alarm"), role: .destructive, action: action)
                Button(tr("Weiter wach werden", "Keep waking up"), role: .cancel) {}
            } message: {
                Text(tr("Die Backup-Alarme für heute werden entfernt.", "Today's backup alarms will be removed."))
            }
    }
}
