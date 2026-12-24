import SwiftUI

struct PracticeView: View {
    @EnvironmentObject var app: AppState
    @FocusState private var isInputFocused: Bool

    @State private var typedText: String = ""
    @State private var isSolved: Bool = false
    @State private var solvedMatch: String = ""
    @State private var hadErrorOnCard: Bool = false
    @State private var avlTip: String = ""
    @State private var blinkCaret: Bool = true
    @State private var showVerbTable: Bool = false

    private let caretTimer = Timer.publish(every: 0.52, on: .main, in: .common).autoconnect()
    private var dark: Bool { app.data.isDark }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg(dark).ignoresSafeArea()

                VStack(spacing: 0) {
                    goalHeader
                        .padding(.top, isInputFocused ? 6 : 12)

                    Spacer(minLength: isInputFocused ? 6 : 16)

                    if let card = app.currentCard,
                       let verb = app.verb(for: card.verbId),
                       let tense = app.tense(for: card.tenseId),
                       let entry = app.form(for: card) {
                        practiceContent(card: card, verb: verb, tense: tense, entry: entry)
                    } else {
                        emptyFilterState
                    }

                    Spacer(minLength: isInputFocused ? 8 : 20)
                }
                .animation(.spring(response: 0.32, dampingFraction: 0.86), value: isInputFocused)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Button("Закрыть") {
                        isInputFocused = false
                    }
                    .font(Theme.font(16, weight: .regular))
                    .foregroundStyle(Theme.blue)

                    Spacer()

                    if isSolved {
                        HStack(spacing: 18) {
                            Button {
                                nextCard(easy: false)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "hand.thumbsdown")
                                    Text("Сложно")
                                }
                                .font(Theme.font(16, weight: .regular))
                                .foregroundStyle(Theme.error)
                            }

                            Button {
                                nextCard(easy: true)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "hand.thumbsup")
                                    Text("Легко")
                                }
                                .font(Theme.font(16, weight: .regular))
                                .foregroundStyle(Theme.success)
                            }
                        }
                    } else {
                        Button("Подсказка") {
                            giveHint()
                        }
                        .font(Theme.font(16, weight: .regular))
                        .foregroundStyle(Theme.blue)
                    }
                }
            }
            .navigationDestination(isPresented: $showVerbTable) {
                if let card = app.currentCard, let verb = app.verb(for: card.verbId) {
                    VerbDetailView(verb: verb, initialTenseId: card.tenseId)
                }
            }
            .onChange(of: app.currentCard) { _, _ in
                resetCardInput()
            }
            .onReceive(caretTimer) { _ in
                if isInputFocused { blinkCaret.toggle() }
            }
        }
    }

    // MARK: - Goal Bar
    private var goalHeader: some View {
        let goal = max(1, app.data.dailyGoal)
        let pct = min(1.0, Double(app.data.todayCount) / Double(goal))

        return VStack(spacing: 7) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track(dark))
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(pct > 0 ? 14 : 0, geo.size.width * pct))
                        .animation(.easeOut(duration: 0.3), value: pct)
                }
            }
            .frame(height: 6)

            HStack {
                Text("Ежедневная цель")
                Spacer()
                Text("\(app.data.todayCount) / \(app.data.dailyGoal)")
            }
            .font(Theme.font(13.5))
            .foregroundStyle(Theme.textSec(dark))
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Main Card & Tools
    private func practiceContent(card: PracticeCard, verb: Verb, tense: TenseInfo, entry: ConjugationForm) -> some View {
        VStack(spacing: isInputFocused ? 14 : 24) {
            // Verb Header
            VStack(spacing: 4) {
                Text(verb.ru)
                    .font(Theme.font(isInputFocused ? 18 : 21, weight: .regular))
                    .foregroundStyle(Theme.textSec(dark))
                    .multilineTextAlignment(.center)
                    .opacity(app.data.displayMode == "hide-translation" ? 0 : 1)

                Text(verb.infinitive)
                    .font(Theme.font(isInputFocused ? 34 : 39, weight: .semibold))
                    .foregroundStyle(Theme.text(dark))
                    .opacity(app.data.displayMode == "hide-infinitive" ? 0 : 1)
            }
            .padding(.horizontal, 16)

            // Input Card with Overlapping Pills
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Text(pronounTitle(card: card, tense: tense))
                        .font(Theme.font(isInputFocused ? 29 : 33, weight: .semibold))
                        .foregroundStyle(Theme.text(dark))
                        .padding(.bottom, isInputFocused ? 14 : 24)

                    ZStack {
                        // Hidden real TextField
                        TextField("", text: $typedText)
                            .focused($isInputFocused)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .keyboardType(.alphabet)
                            .submitLabel(.done)
                            .opacity(0.01)
                            .tint(.clear)
                            .frame(height: 46)
                            .onChange(of: typedText) { _, newVal in
                                evaluateInput(newVal, entry: entry)
                            }
                            .onSubmit {
                                if isSolved { nextCard(easy: true) }
                            }

                        if !isInputFocused && typedText.isEmpty {
                            Capsule()
                                .fill(Color(hex: "5b5e6b"))
                                .frame(width: 215, height: 2)
                        } else {
                            HStack(spacing: 1) {
                                Text(mirrorAttributedText(entry: entry))
                                    .font(Theme.font(31, weight: .medium))
                                    .multilineTextAlignment(.center)

                                if isInputFocused {
                                    RoundedRectangle(cornerRadius: 1)
                                        .fill(Theme.blue)
                                        .frame(width: 2, height: 32)
                                        .opacity(blinkCaret ? 1 : 0)
                                }
                            }
                        }
                    }
                    .frame(minHeight: 46)

                    if !isInputFocused {
                        Text(typedText.isEmpty
                             ? "Нажмите на линию, чтобы начать ввод"
                             : "Нажмите на текст ответа, чтобы продолжить ввод")
                            .font(Theme.font(15))
                            .foregroundStyle(Theme.textSec(dark))
                            .padding(.top, 28)
                    }

                    if !avlTip.isEmpty {
                        Text(avlTip)
                            .font(Theme.font(13))
                            .foregroundStyle(Theme.accent)
                            .multilineTextAlignment(.center)
                            .padding(.top, 8)
                    }
                }
                .padding(.top, isInputFocused ? 30 : 44)
                .padding(.bottom, isInputFocused ? 22 : 28)
                .padding(.horizontal, 22)
                .frame(maxWidth: .infinity, minHeight: isInputFocused ? 172 : 256)
                .background(
                    RoundedRectangle(cornerRadius: isInputFocused ? 28 : 32, style: .continuous)
                        .fill(Theme.cardBg(dark))
                        .shadow(color: .black.opacity(dark ? 0.32 : 0.08), radius: 16, x: 0, y: 10)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    isInputFocused = true
                }
                .padding(.top, 18)

                // Overlapping Tense Pills
                pillsOverlay(tense: tense)
            }
            .padding(.horizontal, 16)

            // 3 Circular Tool Buttons
            HStack(spacing: isInputFocused ? 22 : 24) {
                circleToolButton(icon: "clock.arrow.circlepath", disabled: app.historyStack.isEmpty) {
                    app.goPreviousCard()
                }
                circleToolButton(icon: "book", disabled: false) {
                    isInputFocused = false
                    showVerbTable = true
                }
                circleToolButton(icon: "speaker.wave.2", disabled: false) {
                    app.speak(isSolved ? solvedMatch : verb.infinitive)
                }
            }
        }
    }

    private func pillsOverlay(tense: TenseInfo) -> some View {
        let compact = tense.showMoodPill && (tense.pill.count + tense.mood.count > 23)
        let c1 = tense.style.colors(dark: dark)
        let c2 = PillStyle.mood.colors(dark: dark)

        return HStack(spacing: compact ? 8 : 12) {
            Text(tense.pill)
                .font(Theme.font(compact ? 14.5 : 16.8, weight: .medium))
                .foregroundStyle(c1.fg)
                .padding(.horizontal, compact ? 14 : 20)
                .padding(.vertical, compact ? 6 : 7.5)
                .background(Capsule().fill(c1.bg))

            if tense.showMoodPill {
                Text(tense.mood)
                    .font(Theme.font(compact ? 14.5 : 16.8, weight: .medium))
                    .foregroundStyle(c2.fg)
                    .padding(.horizontal, compact ? 14 : 20)
                    .padding(.vertical, compact ? 6 : 7.5)
                    .background(Capsule().fill(c2.bg))
            }
        }
    }

    private func circleToolButton(icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        let sz: CGFloat = isInputFocused ? 48 : 62
        return Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: isInputFocused ? 19 : 22, weight: .medium))
                .foregroundStyle(Color(hex: "848794"))
                .frame(width: sz, height: sz)
                .background(
                    Circle()
                        .fill(Theme.surface(dark))
                        .shadow(color: .black.opacity(dark ? 0.22 : 0.08), radius: 7, x: 0, y: 4)
                )
        }
        .disabled(disabled)
        .opacity(disabled ? 0.38 : 1.0)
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
            // Если уже решено и продолжают печатать лишнее — не даём сбить зелёный ответ случайно, но разрешаем стирание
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
        app.hapticLight()
        let nextLen = min(matched + 1, bestChars.count)
        typedText = String(bestChars.prefix(nextLen))
    }

    private func nextCard(easy: Bool) {
        guard isSolved else { return }
        app.completeCurrentCard(easy: easy, hadError: hadErrorOnCard)
    }

    private func resetCardInput() {
        typedText = ""
        isSolved = false
        solvedMatch = ""
        hadErrorOnCard = false
        avlTip = ""
    }
}
