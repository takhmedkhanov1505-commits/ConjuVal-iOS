import SwiftUI
import UIKit
import Combine

// MARK: - UIKit Keyboard Bridge & Native Accessory Bar
final class KeyboardBridge: ObservableObject {
    @Published var isFocused: Bool = false
    @Published var kbProgress: CGFloat = 0.0
    @Published var openKbTopY: CGFloat = 500.0

    weak var textField: UITextField?
    private var cancellables = Set<AnyCancellable>()

    // Exact UIKit keyboard spring parameters (curve 7)
    private let kbAnimation: Animation = .interpolatingSpring(mass: 3.0, stiffness: 1000.0, damping: 500.0)

    init() {
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)
            .sink { [weak self] note in
                self?.handleKeyboardFrame(note)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)
            .sink { [weak self] _ in
                guard let self = self else { return }
                withAnimation(self.kbAnimation) {
                    self.kbProgress = 0.0
                }
            }
            .store(in: &cancellables)
    }

    private func handleKeyboardFrame(_ note: Notification) {
        guard let tf = textField, tf.isFirstResponder,
              let info = note.userInfo,
              let endFrame = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else {
            return
        }
        let screenH = tf.window?.windowScene?.screen.bounds.height ?? UIScreen.main.bounds.height
        let overlap = screenH - endFrame.minY

        if overlap > 80 {
            withAnimation(kbAnimation) {
                self.openKbTopY = endFrame.minY
                self.kbProgress = 1.0
            }
        } else {
            withAnimation(kbAnimation) {
                self.kbProgress = 0.0
            }
        }
    }

    func focus() {
        textField?.becomeFirstResponder()
    }

    func dismiss() {
        textField?.resignFirstResponder()
        withAnimation(kbAnimation) {
            kbProgress = 0.0
        }
    }
}

final class KeyboardAccessoryBar: UIView {
    var onClose: (() -> Void)?
    var onHint: (() -> Void)?
    var onHard: (() -> Void)?
    var onEasy: (() -> Void)?

    private let topBorder = UIView()
    private let closeButton = UIButton(type: .system)
    private let hintButton = UIButton(type: .system)
    private let hardButton = UIButton(type: .system)
    private let easyButton = UIButton(type: .system)
    private let solvedStack = UIStackView()

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 44)
    }

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        autoresizingMask = [.flexibleWidth]
        setupViews()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func barFont(_ size: CGFloat = 16.5) -> UIFont {
        UIFont(name: "FiraSans-Regular", size: size) ?? .systemFont(ofSize: size, weight: .regular)
    }

    private func setupViews() {
        let blue = UIColor(red: 47/255, green: 128/255, blue: 237/255, alpha: 1)
        let red = UIColor(red: 255/255, green: 90/255, blue: 95/255, alpha: 1)
        let green = UIColor(red: 123/255, green: 227/255, blue: 82/255, alpha: 1)
        let symCfg = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .regular)

        topBorder.translatesAutoresizingMaskIntoConstraints = false
        addSubview(topBorder)

        closeButton.setTitle("Закрыть", for: .normal)
        closeButton.titleLabel?.font = barFont()
        closeButton.setTitleColor(blue, for: .normal)
        closeButton.addTarget(self, action: #selector(handleClose), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(closeButton)

        hintButton.setTitle("Подсказка", for: .normal)
        hintButton.titleLabel?.font = barFont()
        hintButton.setTitleColor(blue, for: .normal)
        hintButton.addTarget(self, action: #selector(handleHint), for: .touchUpInside)
        hintButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hintButton)

        hardButton.setImage(UIImage(systemName: "hand.thumbsdown", withConfiguration: symCfg), for: .normal)
        hardButton.setTitle(" Сложно", for: .normal)
        hardButton.titleLabel?.font = barFont()
        hardButton.tintColor = red
        hardButton.setTitleColor(red, for: .normal)
        hardButton.addTarget(self, action: #selector(handleHard), for: .touchUpInside)

        easyButton.setImage(UIImage(systemName: "hand.thumbsup", withConfiguration: symCfg), for: .normal)
        easyButton.setTitle(" Легко", for: .normal)
        easyButton.titleLabel?.font = barFont()
        easyButton.tintColor = green
        easyButton.setTitleColor(green, for: .normal)
        easyButton.addTarget(self, action: #selector(handleEasy), for: .touchUpInside)

        solvedStack.axis = .horizontal
        solvedStack.spacing = 20
        solvedStack.alignment = .center
        solvedStack.addArrangedSubview(hardButton)
        solvedStack.addArrangedSubview(easyButton)
        solvedStack.translatesAutoresizingMaskIntoConstraints = false
        solvedStack.isHidden = true
        addSubview(solvedStack)

        NSLayoutConstraint.activate([
            topBorder.topAnchor.constraint(equalTo: topAnchor),
            topBorder.leadingAnchor.constraint(equalTo: leadingAnchor),
            topBorder.trailingAnchor.constraint(equalTo: trailingAnchor),
            topBorder.heightAnchor.constraint(equalToConstant: 0.5),

            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),

            hintButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            hintButton.centerYAnchor.constraint(equalTo: centerYAnchor),

            solvedStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            solvedStack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    func updateState(isSolved: Bool, isDark: Bool) {
        backgroundColor = isDark
            ? UIColor(red: 37/255, green: 39/255, blue: 47/255, alpha: 1)
            : UIColor(red: 236/255, green: 237/255, blue: 242/255, alpha: 1)
        topBorder.backgroundColor = isDark
            ? UIColor(white: 1.0, alpha: 0.08)
            : UIColor(white: 0.0, alpha: 0.12)

        hintButton.isHidden = isSolved
        solvedStack.isHidden = !isSolved
    }

    @objc private func handleClose() { onClose?() }
    @objc private func handleHint() { onHint?() }
    @objc private func handleHard() { onHard?() }
    @objc private func handleEasy() { onEasy?() }
}

struct HiddenKeyboardInput: UIViewRepresentable {
    @Binding var text: String
    var isSolved: Bool
    var isDark: Bool
    @ObservedObject var bridge: KeyboardBridge
    var onTextActivity: () -> Void
    var onHint: () -> Void
    var onHard: () -> Void
    var onEasy: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextField {
        let tf = UITextField(frame: .zero)
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        tf.spellCheckingType = .no
        tf.smartQuotesType = .no
        tf.smartDashesType = .no
        if #available(iOS 17.0, *) {
            tf.inlinePredictionType = .no
        }
        tf.keyboardType = .alphabet
        tf.returnKeyType = .done
        tf.tintColor = .clear
        tf.textColor = .clear
        tf.backgroundColor = .clear
        tf.delegate = context.coordinator
        tf.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)

        let bar = context.coordinator.accessoryBar
        bar.updateState(isSolved: isSolved, isDark: isDark)
        tf.inputAccessoryView = bar

        DispatchQueue.main.async {
            bridge.textField = tf
        }
        return tf
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if bridge.textField !== uiView {
            DispatchQueue.main.async {
                bridge.textField = uiView
            }
        }
        if uiView.text != text {
            uiView.text = text
        }
        uiView.keyboardAppearance = isDark ? .dark : .light
        context.coordinator.accessoryBar.updateState(isSolved: isSolved, isDark: isDark)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: HiddenKeyboardInput
        let accessoryBar = KeyboardAccessoryBar()

        init(_ parent: HiddenKeyboardInput) {
            self.parent = parent
            super.init()

            accessoryBar.onClose = { [weak self] in
                self?.parent.bridge.dismiss()
            }
            accessoryBar.onHint = { [weak self] in
                self?.parent.onHint()
            }
            accessoryBar.onHard = { [weak self] in
                self?.parent.onHard()
            }
            accessoryBar.onEasy = { [weak self] in
                self?.parent.onEasy()
            }
        }

        @objc func textChanged(_ sender: UITextField) {
            let val = sender.text ?? ""
            if parent.text != val {
                parent.text = val
            }
            parent.onTextActivity()
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.bridge.isFocused = true
            parent.onTextActivity()
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.bridge.isFocused = false
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            if parent.isSolved {
                parent.onEasy()
            }
            return false
        }
    }
}

// MARK: - Practice Screen
struct PracticeView: View {
    @EnvironmentObject var app: AppState
    @StateObject private var kb = KeyboardBridge()

    @State private var typedText: String = ""
    @State private var isSolved: Bool = false
    @State private var solvedMatch: String = ""
    @State private var hadErrorOnCard: Bool = false
    @State private var avlTip: String = ""
    @State private var blinkCaret: Bool = true
    @State private var lastCaretReset: Date = Date()
    @State private var showVerbTable: Bool = false

    private let caretTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    private var dark: Bool { app.data.isDark }

    private var screenBg: Color { dark ? Color(hex: "1d1f25") : Color(hex: "f2f2f7") }
    private var cardSurface: Color { dark ? Color(hex: "181a20") : Color.white }
    private var circleSurface: Color { dark ? Color(hex: "25272f") : Color.white }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let globalTop = geo.frame(in: .global).minY
                let closedH = geo.size.height
                let rawOpenH = max(280, kb.openKbTopY - globalTop)
                let t = kb.kbProgress

                ZStack(alignment: .top) {
                    screenBg.ignoresSafeArea()

                    // Hidden native UITextField driving iOS keyboard + attached flat accessory bar
                    HiddenKeyboardInput(
                        text: $typedText,
                        isSolved: isSolved,
                        isDark: dark,
                        bridge: kb,
                        onTextActivity: { holdCaretSolid() },
                        onHint: { giveHint() },
                        onHard: { nextCard(easy: false) },
                        onEasy: { nextCard(easy: true) }
                    )
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .allowsHitTesting(false)

                    VStack(spacing: 0) {
                        // Stationary Goal Header (never jumps when keyboard opens)
                        goalHeader
                            .padding(.top, 8)

                        if let card = app.currentCard,
                           let verb = app.verb(for: card.verbId),
                           let tense = app.tense(for: card.tenseId),
                           let entry = app.form(for: card) {
                            let goalH: CGFloat = 34
                            let remClosed = max(420, closedH - goalH)
                            let remOpen = max(250, rawOpenH - goalH)

                            practiceLayout(
                                card: card,
                                verb: verb,
                                tense: tense,
                                entry: entry,
                                remClosed: remClosed,
                                remOpen: remOpen,
                                t: t
                            )
                        } else {
                            Spacer()
                            emptyFilterState
                            Spacer()
                        }
                    }
                }
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .navigationDestination(isPresented: $showVerbTable) {
                if let card = app.currentCard, let verb = app.verb(for: card.verbId) {
                    VerbDetailView(verb: verb, initialTenseId: card.tenseId)
                }
            }
            .onChange(of: typedText) { _, newVal in
                if let card = app.currentCard, let entry = app.form(for: card) {
                    evaluateInput(newVal, entry: entry)
                }
            }
            .onChange(of: app.currentCard) { _, _ in
                resetCardInput()
            }
            .onReceive(caretTimer) { _ in
                if kb.isFocused && Date().timeIntervalSince(lastCaretReset) >= 0.45 {
                    blinkCaret.toggle()
                }
            }
            .onDisappear {
                if kb.isFocused { kb.dismiss() }
            }
        }
    }

    // MARK: - Goal Bar (4pt thin & stationary like original)
    private var goalHeader: some View {
        let goal = max(1, app.data.dailyGoal)
        let pct = min(1.0, Double(app.data.todayCount) / Double(goal))

        return VStack(spacing: 5) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(dark ? Color(hex: "2b2e37") : Color(hex: "dcdce2"))
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(pct > 0 ? 12 : 0, geo.size.width * pct))
                        .animation(.easeOut(duration: 0.28), value: pct)
                }
            }
            .frame(height: 4)

            HStack {
                Text("Ежедневная цель")
                Spacer()
                Text("\(app.data.todayCount) / \(app.data.dailyGoal)")
            }
            .font(Theme.font(12.5))
            .foregroundStyle(Theme.textSec(dark))
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Deterministic Interpolated Layout
    private func practiceLayout(
        card: PracticeCard,
        verb: Verb,
        tense: TenseInfo,
        entry: ConjugationForm,
        remClosed: CGFloat,
        remOpen: CGFloat,
        t: CGFloat
    ) -> some View {
        // Scale down slightly only on compact screens (e.g. SE or extra tall keyboards)
        let s = min(1.0, remOpen / 372.0)

        let topGap = lerp(remClosed * 0.082, 16 * s, t)
        let verbToCardGap = lerp(remClosed * 0.112, 44 * s, t) // to card top edge (pills sit 16pt higher)
        let cardH = lerp(min(306, remClosed * 0.445), 168 * s, t)
        let pronounTop = lerp(66, 38 * s, t)
        let inputCenterY = lerp(162, 108 * s, t)
        let cardToButtonsGap = lerp(36, 18 * s, t)
        let btnSize = lerp(64, 46 * s, t)
        let btnScale = btnSize / 64.0
        let btnSpacing = lerp(26, 20, t)
        let closedElementsAlpha = Double(max(0, 1.0 - t * 2.4))

        return VStack(spacing: 0) {
            Spacer().frame(height: topGap)

            // Verb Translation & Infinitive (constant font sizes — zero glyph flicker)
            VStack(spacing: 3) {
                Text(verb.ru)
                    .font(Theme.font(19, weight: .regular))
                    .foregroundStyle(Theme.textSec(dark))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                    .opacity(app.data.displayMode == "hide-translation" ? 0 : 1)

                Text(verb.infinitive)
                    .font(Theme.font(35, weight: .semibold))
                    .foregroundStyle(Theme.text(dark))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(app.data.displayMode == "hide-infinitive" ? 0 : 1)
            }
            .frame(minHeight: 62)
            .padding(.horizontal, 20)

            Spacer().frame(height: max(18, verbToCardGap - 16))

            // Main Card + Overlapping Tense Pills (32pt tall -> 16pt overlap)
            ZStack(alignment: .top) {
                // Card Body
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(cardSurface)
                        .shadow(color: .black.opacity(dark ? 0.34 : 0.08), radius: 18, x: 0, y: 10)

                    // Pronoun
                    Text(pronounTitle(card: card, tense: tense))
                        .font(Theme.font(32, weight: .semibold))
                        .foregroundStyle(Theme.text(dark))
                        .padding(.top, pronounTop)

                    // Input Line + Typed Text + Blinking Blue Cursor
                    ZStack {
                        if typedText.isEmpty {
                            Capsule()
                                .fill(Color(hex: "525562"))
                                .frame(width: 220, height: 1.5)
                                .opacity(closedElementsAlpha)
                        }

                        HStack(spacing: 1.5) {
                            if !typedText.isEmpty {
                                Text(mirrorAttributedText(entry: entry))
                                    .font(Theme.font(31, weight: .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }

                            if kb.isFocused {
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(Theme.blue)
                                    .frame(width: 2, height: 34)
                                    .opacity(blinkCaret ? 1 : 0)
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                    .frame(height: 44)
                    .offset(y: inputCenterY - 22)

                    // Closed Hint Prompt (anchored smoothly near card bottom)
                    VStack(spacing: 0) {
                        Spacer()
                        Text(typedText.isEmpty
                             ? "Нажмите на линию, чтобы начать ввод"
                             : "Нажмите на текст ответа, чтобы продолжить ввод")
                            .font(Theme.font(13.5, weight: .regular))
                            .foregroundStyle(Theme.textSec(dark))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 42)
                    }
                    .opacity(closedElementsAlpha)
                    .allowsHitTesting(false)

                    // AVL Tip (if triggered)
                    if !avlTip.isEmpty {
                        VStack {
                            Spacer()
                            Text(avlTip)
                                .font(Theme.font(12.5))
                                .foregroundStyle(Theme.accent)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                                .padding(.horizontal, 18)
                                .padding(.bottom, 10)
                        }
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: cardH)
                .contentShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .onTapGesture {
                    holdCaretSolid()
                    kb.focus()
                }
                .padding(.top, 16)

                // Tense Pills centered strictly on the top edge of the card
                pillsOverlay(tense: tense)
            }
            .padding(.horizontal, 16)

            Spacer().frame(height: cardToButtonsGap)

            // 3 Circular Tool Buttons (GPU-scaled without SF Symbol snap)
            HStack(spacing: btnSpacing) {
                circleToolButton(icon: "clock.arrow.circlepath", scale: btnScale, boxSize: btnSize, disabled: app.historyStack.isEmpty) {
                    app.goPreviousCard()
                }
                circleToolButton(icon: "book", scale: btnScale, boxSize: btnSize, disabled: false) {
                    kb.dismiss()
                    showVerbTable = true
                }
                circleToolButton(icon: "speaker.wave.2", scale: btnScale, boxSize: btnSize, disabled: false) {
                    app.speak(isSolved ? solvedMatch : verb.infinitive)
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func pillsOverlay(tense: TenseInfo) -> some View {
        let compact = tense.showMoodPill && (tense.pill.count + tense.mood.count > 23)
        let c1 = tense.style.colors(dark: dark)
        let c2 = PillStyle.mood.colors(dark: dark)

        return HStack(spacing: compact ? 8 : 10) {
            Text(tense.pill)
                .font(Theme.font(compact ? 14.5 : 16, weight: .medium))
                .foregroundStyle(c1.fg)
                .padding(.horizontal, compact ? 14 : 18)
                .frame(height: 32)
                .background(Capsule().fill(c1.bg))

            if tense.showMoodPill {
                Text(tense.mood)
                    .font(Theme.font(compact ? 14.5 : 16, weight: .medium))
                    .foregroundStyle(c2.fg)
                    .padding(.horizontal, compact ? 14 : 18)
                    .frame(height: 32)
                    .background(Capsule().fill(c2.bg))
            }
        }
    }

    private func circleToolButton(icon: String, scale: CGFloat, boxSize: CGFloat, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(Color(hex: "858895"))
                .frame(width: 64, height: 64)
                .background(
                    Circle()
                        .fill(circleSurface)
                        .shadow(color: .black.opacity(dark ? 0.26 : 0.08), radius: 8, x: 0, y: 4)
                )
                .scaleEffect(scale)
                .frame(width: boxSize, height: boxSize)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.42 : 1.0)
    }

    private var emptyFilterState: some View {
        VStack(spacing: 10) {
            Text("Нет карточек")
                .font(Theme.font(22, weight: .semibold))
                .foregroundStyle(Theme.text(dark))
            Text("Откройте «Настройки», чтобы выбрать времена, типы глаголов и местоимения.")
                .font(Theme.font(15))
                .foregroundStyle(Theme.textSec(dark))
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24).fill(Theme.surface(dark)))
        .padding(.horizontal, 20)
    }

    // MARK: - Input Logic
    private func holdCaretSolid() {
        blinkCaret = true
        lastCaretReset = Date()
    }

    private func pronounTitle(card: PracticeCard, tense: TenseInfo) -> String {
        if tense.id == "imperatiu" || tense.id == "imperatiu_neg" {
            if card.pronounIdx == 2 { return "vosté" }
            if card.pronounIdx == 5 { return "vostés" }
        }
        return PronounInfo.all[card.pronounIdx].label
    }

    private func normalize(_ s: String) -> String {
        s.lowercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private func findBestTarget(typed: String, targets: [String]) -> String {
        var best = targets[0]
        var bestScore = -1
        let tChars = Array(typed)

        for target in targets {
            let tl = Array(target.lowercased())
            var exact = 0
            var accentless = 0
            let n = min(tChars.count, tl.count)

            for i in 0..<n {
                if tChars[i] == tl[i] { exact += 1 } else { break }
            }
            for i in 0..<n {
                if AppState.stripAccents(String(tChars[i])) == AppState.stripAccents(String(tl[i])) {
                    accentless += 1
                } else { break }
            }
            let score = exact * 10 + accentless
            if score > bestScore {
                bestScore = score
                best = target
            }
        }
        return best
    }

    private func evaluateInput(_ raw: String, entry: ConjugationForm) {
        if isSolved {
            if AppState.stripAccents(normalize(raw)) == AppState.stripAccents(solvedMatch.lowercased()) {
                return
            }
        }

        let norm = normalize(raw)
        let targets = entry.acceptedForms

        if !norm.isEmpty, let match = targets.first(where: { AppState.stripAccents($0.lowercased()) == AppState.stripAccents(norm) }) {
            isSolved = true
            solvedMatch = match
            app.hapticSuccess()
            if match != targets[0] {
                avlTip = "Верно (допустимый вариант AVL; основная форма: \(targets[0]))."
            } else {
                avlTip = ""
            }
            return
        }

        isSolved = false
        solvedMatch = ""

        let bestLower = Array(findBestTarget(typed: norm, targets: targets).lowercased())
        let rawChars = Array(raw)
        var hasErr = false
        for i in rawChars.indices {
            let ch = String(rawChars[i]).lowercased()
            if i >= bestLower.count || AppState.stripAccents(ch) != AppState.stripAccents(String(bestLower[i])) {
                hasErr = true
                hadErrorOnCard = true
            }
        }

        if let trap = AppState.centralTraps[norm] {
            avlTip = trap
        } else if !hasErr {
            avlTip = ""
        }
    }

    private func mirrorAttributedText(entry: ConjugationForm) -> AttributedString {
        var res = AttributedString()
        if isSolved {
            var done = AttributedString(solvedMatch)
            done.foregroundColor = Theme.success
            return done
        }

        let targets = entry.acceptedForms
        let bestLower = Array(findBestTarget(typed: typedText.lowercased(), targets: targets).lowercased())
        let rawChars = Array(typedText)

        for i in rawChars.indices {
            let chStr = rawChars[i] == " " ? "\u{00A0}" : String(rawChars[i])
            var seg = AttributedString(chStr)
            let normCh = String(rawChars[i]).lowercased()
            if i < bestLower.count && AppState.stripAccents(normCh) == AppState.stripAccents(String(bestLower[i])) {
                seg.foregroundColor = Theme.text(dark)
            } else {
                seg.foregroundColor = Theme.error
            }
            res.append(seg)
        }
        return res
    }

    private func giveHint() {
        guard let card = app.currentCard, let entry = app.form(for: card), !isSolved else { return }
        let targets = entry.acceptedForms
        let typedLow = Array(typedText.lowercased())
        let best = findBestTarget(typed: typedText.lowercased(), targets: targets)
        let bestChars = Array(best)
        let bestLow = Array(best.lowercased())

        var matched = 0
        for i in 0..<min(typedLow.count, bestLow.count) {
            if AppState.stripAccents(String(typedLow[i])) == AppState.stripAccents(String(bestLow[i])) {
                matched += 1
            } else { break }
        }

        hadErrorOnCard = true
        holdCaretSolid()
        app.hapticLight()
        let nextLen = min(matched + 1, bestChars.count)
        typedText = String(bestChars.prefix(nextLen))
    }

    private func nextCard(easy: Bool) {
        guard isSolved else { return }
        holdCaretSolid()
        app.completeCurrentCard(easy: easy, hadError: hadErrorOnCard)
    }

    private func resetCardInput() {
        typedText = ""
        isSolved = false
        solvedMatch = ""
        hadErrorOnCard = false
        avlTip = ""
        holdCaretSolid()
    }
}
