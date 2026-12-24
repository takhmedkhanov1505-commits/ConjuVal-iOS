import SwiftUI
import AVFoundation
import UIKit

struct VerbStat: Codable {
    var ok: Int = 0
    var hard: Int = 0
}

struct PersistedData: Codable {
    var isDark: Bool = true
    var dailyGoal: Int = 50
    var soundEnabled: Bool = true
    var displayMode: String = "both" // both, hide-translation, hide-infinitive
    var enabledTenses: [String: Bool] = [:]
    var enabledGroups: [String: Bool] = ["ar": true, "er": true, "ir": true]
    var enabledSubtypes: [String: Bool] = ["regular": true, "ortho": true, "inchoative": true, "irregular": true]
    var enabledPronouns: [Bool] = [true, true, true, true, true, true]
    var excludedVerbs: Set<String> = []
    var excludedForms: Set<String> = []

    var progressDate: String = ""
    var todayCount: Int = 0
    var streak: Int = 0
    var weights: [String: Double] = [:]
    var verbStats: [String: VerbStat] = [:]
}

final class AppState: ObservableObject {
    @Published var verbs: [Verb] = []
    @Published var data: PersistedData = PersistedData()
    @Published var currentCard: PracticeCard?
    @Published var historyStack: [PracticeCard] = []

    private var verbMap: [String: Verb] = [:]
    private let storageKey = "conjuval_native_v1"
    private let synthesizer = AVSpeechSynthesizer()

    static let centralTraps: [String: String] = [
        "parlo": "В норме AVL используется окончание -e: parle.",
        "dono": "В норме AVL используется окончание -e: done.",
        "parli": "В валенсийском Subjuntiu — parle (не parli).",
        "parlis": "В валенсийском Subjuntiu — parles (не parlis).",
        "parlin": "В валенсийском Subjuntiu — parlen (не parlin).",
        "sigui": "В норме AVL — siga (или sia).",
        "siguis": "В норме AVL — sigues (или sies).",
        "siguin": "В норме AVL — siguen (или sien).",
        "estigui": "В норме AVL — estiga.",
        "hagi": "В норме AVL — haja.",
        "vagi": "В норме AVL — vaja.",
        "faci": "В норме AVL — faça.",
        "digui": "В норме AVL — diga.",
        "pugui": "В норме AVL — puga.",
        "vulgui": "В норме AVL — vulga.",
        "vingui": "В норме AVL — vinga.",
        "vegi": "В норме AVL — veja.",
        "prengui": "В норме AVL — prenga.",
        "surto": "В валенсийском используется eixir → isc.",
        "surt": "В валенсийском используется eixir → ix.",
        "surti": "В норме AVL — isca."
    ]

    init() {
        loadVerbs()
        loadPersisted()
        pickNextCard(pushHistory: false)
    }

    private func loadVerbs() {
        guard let url = Bundle.main.url(forResource: "verbs", withExtension: "json")
               ?? Bundle.main.url(forResource: "verbs", withExtension: "json", subdirectory: "Resources"),
              let raw = try? Data(contentsOf: url),
              var decoded = try? JSONDecoder().decode([Verb].self, from: raw) else {
            return
        }
        for i in decoded.indices {
            VerbBuilder.ensureAllTenses(&decoded[i])
        }
        self.verbs = decoded
        self.verbMap = Dictionary(uniqueKeysWithValues: decoded.map { ($0.id, $0) })
    }

    private static func todayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func loadPersisted() {
        var def = PersistedData()
        for t in TenseInfo.all { def.enabledTenses[t.id] = true }
        def.progressDate = Self.todayKey()

        if let raw = UserDefaults.standard.data(forKey: storageKey),
           var saved = try? JSONDecoder().decode(PersistedData.self, from: raw) {
            for t in TenseInfo.all where saved.enabledTenses[t.id] == nil {
                saved.enabledTenses[t.id] = true
            }
            if saved.enabledPronouns.count != 6 {
                saved.enabledPronouns = [true, true, true, true, true, true]
            }
            if saved.progressDate != Self.todayKey() {
                saved.progressDate = Self.todayKey()
                saved.todayCount = 0
            }
            self.data = saved
        } else {
            self.data = def
        }
    }

    func save() {
        if data.progressDate != Self.todayKey() {
            data.progressDate = Self.todayKey()
            data.todayCount = 0
        }
        if let encoded = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }

    func verb(for id: String) -> Verb? { verbMap[id] }
    func tense(for id: String) -> TenseInfo? { TenseInfo.all.first { $0.id == id } }

    var filteredVerbs: [Verb] {
        verbs.filter { v in
            if data.excludedVerbs.contains(v.id) { return false }
            if data.enabledGroups[v.group] != true { return false }
            if data.enabledSubtypes[v.classifiedSubtype] != true { return false }
            return true
        }
    }

    var activeTenses: [TenseInfo] {
        TenseInfo.all.filter { data.enabledTenses[$0.id] == true }
    }

    var activePronouns: [PronounInfo] {
        PronounInfo.all.filter { data.enabledPronouns[$0.idx] }
    }

    var learnedVerbsCount: Int {
        verbs.filter { v in
            if let st = data.verbStats[v.id], st.ok >= 3, st.ok >= st.hard { return true }
            return false
        }.count
    }

    func form(for card: PracticeCard) -> ConjugationForm? {
        guard let v = verb(for: card.verbId),
              let arr = v.tenses[card.tenseId],
              card.pronounIdx < arr.count else { return nil }
        return arr[card.pronounIdx]
    }

    func pickNextCard(pushHistory: Bool = true) {
        let fVerbs = filteredVerbs
        let fTenses = activeTenses
        let fPronouns = activePronouns

        guard !fVerbs.isEmpty, !fTenses.isEmpty, !fPronouns.isEmpty else {
            currentCard = nil
            return
        }

        var pool: [(card: PracticeCard, w: Double)] = []
        var totalWeight: Double = 0
        let prevKey = currentCard?.key

        for v in fVerbs {
            for t in fTenses {
                guard let arr = v.tenses[t.id] else { continue }
                for p in fPronouns {
                    guard p.idx < arr.count, arr[p.idx] != nil else { continue }
                    let c = PracticeCard(verbId: v.id, tenseId: t.id, pronounIdx: p.idx)
                    if data.excludedForms.contains(c.key) { continue }
                    var w = data.weights[c.key] ?? 3.0
                    if c.key == prevKey && (fVerbs.count * fTenses.count * fPronouns.count) > 1 {
                        w = 0.05
                    }
                    pool.append((c, w))
                    totalWeight += w
                }
            }
        }

        guard !pool.isEmpty else {
            currentCard = nil
            return
        }

        var r = Double.random(in: 0..<totalWeight)
        var chosen = pool[0].card
        for item in pool {
            r -= item.w
            if r <= 0 {
                chosen = item.card
                break
            }
        }

        if pushHistory, let cur = currentCard {
            historyStack.append(cur)
            if historyStack.count > 25 { historyStack.removeFirst() }
        }
        currentCard = chosen
    }

    func goPreviousCard() {
        guard let prev = historyStack.popLast() else { return }
        currentCard = prev
        hapticLight()
    }

    func completeCurrentCard(easy: Bool, hadError: Bool) {
        guard let card = currentCard else { return }
        let curW = data.weights[card.key] ?? 3.0
        if easy {
            data.weights[card.key] = max(0.6, curW * 0.6)
            data.streak = hadError ? 0 : data.streak + 1
        } else {
            data.weights[card.key] = min(10.0, curW + 2.5)
            data.streak = 0
        }

        var st = data.verbStats[card.verbId] ?? VerbStat()
        if easy && !hadError { st.ok += 1 } else { st.hard += 1 }
        data.verbStats[card.verbId] = st

        data.todayCount += 1
        save()
        hapticLight()
        pickNextCard(pushHistory: true)
    }

    func resetProgress() {
        data.progressDate = Self.todayKey()
        data.todayCount = 0
        data.streak = 0
        data.weights = [:]
        data.verbStats = [:]
        historyStack.removeAll()
        save()
        pickNextCard(pushHistory: false)
    }

    func speak(_ text: String) {
        guard data.soundEnabled, !text.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        synthesizer.stopSpeaking(at: .immediate)
        let utt = AVSpeechUtterance(string: text)
        utt.voice = AVSpeechSynthesisVoice(language: "ca-ES") ?? AVSpeechSynthesisVoice(language: "es-ES")
        utt.rate = 0.47
        synthesizer.speak(utt)
    }

    func hapticSuccess() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func hapticLight() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func stripAccents(_ str: String) -> String {
        str.folding(options: .diacriticInsensitive, locale: .current)
    }
}
