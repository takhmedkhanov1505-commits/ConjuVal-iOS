import SwiftUI
import UIKit

// MARK: - Theme & Fonts
enum Theme {
    static func bg(_ dark: Bool) -> Color { dark ? Color(hex: "1f2026") : Color(hex: "f2f2f7") }
    static func surface(_ dark: Bool) -> Color { dark ? Color(hex: "282a32") : Color.white }
    static func surfaceAlt(_ dark: Bool) -> Color { dark ? Color(hex: "32343e") : Color(hex: "ececf1") }
    static func cardBg(_ dark: Bool) -> Color { dark ? Color(hex: "18191e") : Color.white }
    static func text(_ dark: Bool) -> Color { dark ? Color(hex: "e6e7ec") : Color(hex: "111827") }
    static func textSec(_ dark: Bool) -> Color { dark ? Color(hex: "8f929e") : Color(hex: "6b7280") }
    static func textMuted(_ dark: Bool) -> Color { dark ? Color(hex: "686b77") : Color(hex: "9ca3af") }
    static func track(_ dark: Bool) -> Color { dark ? Color(hex: "32343e") : Color(hex: "dcdce2") }

    static let accent = Color(hex: "ff8c24")
    static let blue = Color(hex: "2f80ed")
    static let error = Color(hex: "ff5a5f")
    static let success = Color(hex: "7be352")
    static let irr = Color(hex: "ff6b7a")

    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold: name = "FiraSans-Bold"
        case .semibold: name = "FiraSans-SemiBold"
        case .medium: name = "FiraSans-Medium"
        default: name = "FiraSans-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight)
    }
}

extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Data Structures
struct ConjugationForm: Codable, Hashable {
    var f: String
    var alt: [String]?
    var irr: Bool
    var note: String?
    var fmt: String?

    var acceptedForms: [String] {
        [f] + (alt ?? [])
    }
}

struct Verb: Codable, Identifiable {
    var id: String
    var infinitive: String
    var altInfinitive: String?
    var ru: String
    var es: String
    var group: String
    var regular: Bool
    var subtype: String?
    var note: String
    var gerundi: ConjugationForm?
    var participi: ConjugationForm?
    var tenses: [String: [ConjugationForm?]]

    var displayTitle: String {
        if let alt = altInfinitive, !alt.isEmpty {
            return "\(infinitive) / \(alt)"
        }
        return infinitive
    }

    var classifiedSubtype: String {
        if let s = subtype, !s.isEmpty { return s }
        if !regular { return "irregular" }
        if group == "ir", let p0 = tenses["present"]?.first ?? nil, p0.f.hasSuffix("isc") {
            return "inchoative"
        }
        let stem = VerbBuilder.getStem(infinitive)
        if let last = stem.last, ["c", "ç", "g", "j"].contains(last) {
            return "ortho"
        }
        return "regular"
    }
}

enum PillStyle {
    case present, perfet, imperfet, plusquam, futur, condicional, imperatiu, mood

    func colors(dark: Bool) -> (bg: Color, fg: Color) {
        if dark {
            switch self {
            case .present: return (Color(hex: "213a4a"), Color(hex: "78c2e4"))
            case .perfet: return (Color(hex: "2e2a52"), Color(hex: "a5a0e8"))
            case .imperfet: return (Color(hex: "48204e"), Color(hex: "dc8ee8"))
            case .plusquam: return (Color(hex: "4a2e1f"), Color(hex: "df986b"))
            case .futur: return (Color(hex: "28421b"), Color(hex: "89d964"))
            case .condicional: return (Color(hex: "463e1b"), Color(hex: "dcd067"))
            case .imperatiu: return (Color(hex: "491f2a"), Color(hex: "e0869a"))
            case .mood: return (Color(hex: "353845"), Color(hex: "aeb4c4"))
            }
        } else {
            switch self {
            case .present: return (Color(hex: "e0f4f8"), Color(hex: "0e7490"))
            case .perfet: return (Color(hex: "e8e6fb"), Color(hex: "4338ca"))
            case .imperfet: return (Color(hex: "f8e5fa"), Color(hex: "86198f"))
            case .plusquam: return (Color(hex: "faece4"), Color(hex: "9a3412"))
            case .futur: return (Color(hex: "e4f7dc"), Color(hex: "15803d"))
            case .condicional: return (Color(hex: "fef9c3"), Color(hex: "854d0e"))
            case .imperatiu: return (Color(hex: "fce7f3"), Color(hex: "be185d"))
            case .mood: return (Color(hex: "e5e7eb"), Color(hex: "4b5563"))
            }
        }
    }
}

struct TenseInfo: Identifiable, Hashable {
    let id: String
    let moodGroup: String // indicatiu, subjuntiu, altres
    let pill: String
    let mood: String
    let showMoodPill: Bool
    let style: PillStyle
    let tableHeader: String
    let name: String
    let tip: String
    let example: String

    static let all: [TenseInfo] = [
        TenseInfo(id: "present", moodGroup: "indicatiu", pill: "Present", mood: "Indicatiu", showMoodPill: false, style: .present, tableHeader: "PRESENT", name: "Present", tip: "Настоящее время изъявительного наклонения (норма AVL: 1-е л. -AR на -e, инхоативные -IR на -isc/-ixes/-ix).", example: "Jo parle valencià cada dia."),
        TenseInfo(id: "perifrastic", moodGroup: "indicatiu", pill: "Passat perifràstic", mood: "Indicatiu", showMoodPill: false, style: .perfet, tableHeader: "PASSAT PERIFRÀSTIC", name: "Passat perifràstic", tip: "Завершённое действие в прошлом (аналог Pretérito indefinido): vaig / vas (vares) / va + инфинитив.", example: "Ahir vaig anar a la platja."),
        TenseInfo(id: "imperfet", moodGroup: "indicatiu", pill: "Pretèrit imperfet", mood: "Indicatiu", showMoodPill: false, style: .imperfet, tableHeader: "PRETÈRIT IMPERFET", name: "Pretèrit imperfet", tip: "Длительное или повторяющееся действие в прошлом (-ava для -AR, -ia для -ER/-IR).", example: "Quan era menut, parlava molt."),
        TenseInfo(id: "condicional", moodGroup: "indicatiu", pill: "Condicional", mood: "Indicatiu", showMoodPill: false, style: .condicional, tableHeader: "CONDICIONAL SIMPLE", name: "Condicional", tip: "Условное наклонение: основа Futur + окончания -ia, -ies, -ia, -íem, -íeu, -ien.", example: "M'agradaria viure a València."),
        TenseInfo(id: "futur", moodGroup: "indicatiu", pill: "Futur", mood: "Indicatiu", showMoodPill: false, style: .futur, tableHeader: "FUTUR", name: "Futur", tip: "Будущее время: основа будущего времени + -é, -às, -à, -em, -eu, -an.", example: "Demà vindré a València."),
        TenseInfo(id: "indefinit", moodGroup: "indicatiu", pill: "Perfet compost", mood: "Indicatiu", showMoodPill: false, style: .perfet, tableHeader: "PERFET COMPOST", name: "Perfet compost", tip: "Составное прошедшее время, связанное с настоящим (аналог Pretérito perfecto): he, has, ha... + participi.", example: "Hui he parlat amb ell."),
        TenseInfo(id: "plusquamperfet", moodGroup: "indicatiu", pill: "Pretèrit plusquamperfet", mood: "Indicatiu", showMoodPill: false, style: .plusquam, tableHeader: "PRETÈRIT PLUSQUAMPERFET", name: "Pretèrit plusquamperfet", tip: "Предпрошедшее время: havia, havies, havia... + participi.", example: "Ja havia eixit quan vas arribar."),
        TenseInfo(id: "condicional_perfet", moodGroup: "indicatiu", pill: "Condicional perfet", mood: "Indicatiu", showMoodPill: false, style: .condicional, tableHeader: "CONDICIONAL PERFET", name: "Condicional perfet", tip: "Составное условное время: hauria, hauries... + participi.", example: "Jo ho hauria fet millor."),
        TenseInfo(id: "futur_perfet", moodGroup: "indicatiu", pill: "Futur perfet", mood: "Indicatiu", showMoodPill: false, style: .futur, tableHeader: "FUTUR PERFET", name: "Futur perfet", tip: "Будущее совершённое время: hauré, hauràs... + participi.", example: "Demà ja hauré acabat."),

        TenseInfo(id: "subjuntiu", moodGroup: "subjuntiu", pill: "Present", mood: "Subjuntiu", showMoodPill: true, style: .present, tableHeader: "PRESENT DE SUBJUNTIU", name: "Present de Subjuntiu", tip: "Настоящее время Subjuntiu (норма AVL: -e/-es/-e для -AR; -a/-es/-a для -ER/-IR).", example: "Espere que pugues vindre."),
        TenseInfo(id: "imperfet_subj_ra", moodGroup: "subjuntiu", pill: "Imperfet (-ra)", mood: "Subjuntiu", showMoodPill: true, style: .imperfet, tableHeader: "IMPERFET DE SUBJUNTIU (-RA)", name: "Imperfet de Subjuntiu (-ra)", tip: "Основная живая валенсийская форма Imperfet de Subjuntiu на -ara / -era / -ira.", example: "Si tinguera temps, aniria."),
        TenseInfo(id: "imperfet_subj_se", moodGroup: "subjuntiu", pill: "Imperfet (-se)", mood: "Subjuntiu", showMoodPill: true, style: .imperfet, tableHeader: "IMPERFET DE SUBJUNTIU (-SE)", name: "Imperfet de Subjuntiu (-se)", tip: "Параллельная литературная форма Imperfet de Subjuntiu на -às / -és / -ís.", example: "Si tingués temps, aniria."),
        TenseInfo(id: "perfet_subj", moodGroup: "subjuntiu", pill: "Pretèrit perfet", mood: "Subjuntiu", showMoodPill: true, style: .perfet, tableHeader: "PRETÈRIT PERFET DE SUBJUNTIU", name: "Pretèrit perfet de Subjuntiu", tip: "Составное прошедшее Subjuntiu по норме AVL: haja, hages, haja, hàgem, hàgeu, hagen + participi.", example: "Espere que haja arribat bé."),
        TenseInfo(id: "plusquamperfet_subj", moodGroup: "subjuntiu", pill: "Pretèrit plusquamperfet", mood: "Subjuntiu", showMoodPill: true, style: .plusquam, tableHeader: "PLUSQUAMPERFET DE SUBJUNTIU", name: "Plusquamperfet de Subjuntiu", tip: "Предпрошедшее Subjuntiu по норме AVL: haguera, hagueres... (или hagués...) + participi.", example: "Si ho haguera sabut, hauria vingut."),

        TenseInfo(id: "imperatiu", moodGroup: "altres", pill: "Imperatiu", mood: "Imperatiu", showMoodPill: false, style: .imperatiu, tableHeader: "IMPERATIU", name: "Imperatiu", tip: "Повелительное наклонение (утвердительное). Для vosté / vostés используются формы Present de Subjuntiu.", example: "Parla valencià! / Vine ací!"),
        TenseInfo(id: "imperatiu_neg", moodGroup: "altres", pill: "Imperatiu negatiu", mood: "Imperatiu", showMoodPill: false, style: .imperatiu, tableHeader: "IMPERATIU NEGATIU", name: "Imperatiu negatiu", tip: "Отрицательный императив: всегда образуется как «no + Present de Subjuntiu».", example: "No parles tan ràpid! / No vingues tard!")
    ]
}

struct PronounInfo: Identifiable, Hashable {
    let idx: Int
    let label: String
    let tableLabel: String
    let example: String
    var id: Int { idx }

    static let all: [PronounInfo] = [
        PronounInfo(idx: 0, label: "jo", tableLabel: "jo", example: "jo parle"),
        PronounInfo(idx: 1, label: "tu", tableLabel: "tu", example: "tu parles"),
        PronounInfo(idx: 2, label: "ell / ella", tableLabel: "ell/ella/vosté", example: "ell parla"),
        PronounInfo(idx: 3, label: "nosaltres", tableLabel: "nosaltres", example: "nosaltres parlem"),
        PronounInfo(idx: 4, label: "vosaltres", tableLabel: "vosaltres", example: "vosaltres parleu"),
        PronounInfo(idx: 5, label: "ells / elles", tableLabel: "ells/elles/vostés", example: "ells parlen")
    ]
}

struct PracticeCard: Hashable {
    let verbId: String
    let tenseId: String
    let pronounIdx: Int

    var key: String { "\(verbId):\(tenseId):\(pronounIdx)" }
}

// MARK: - Auto-Builder & Red-Letter Diff Highlighter
enum VerbBuilder {
    static func getStem(_ inf: String) -> String {
        for suf in ["ar", "er", "ir", "re"] {
            if inf.hasSuffix(suf) { return String(inf.dropLast(2)) }
        }
        return inf
    }

    static func ensureAllTenses(_ verb: inout Verb) {
        let stem = getStem(verb.infinitive)
        if verb.gerundi == nil {
            let gEnd = verb.group == "ar" ? "ant" : (verb.group == "ir" ? "int" : "ent")
            verb.gerundi = ConjugationForm(f: stem + gEnd, alt: nil, irr: false, note: nil, fmt: nil)
        }
        if verb.participi == nil {
            let pEnd = verb.group == "ar" ? "at" : (verb.group == "ir" ? "it" : "ut")
            verb.participi = ConjugationForm(f: stem + pEnd, alt: nil, irr: false, note: nil, fmt: nil)
        }

        let partObj = verb.participi!
        let partMain = partObj.f
        let partAlts = partObj.alt ?? []

        func buildCompound(_ auxList: [String], _ auxAlts: [Int: [String]] = [:]) -> [ConjugationForm?] {
            auxList.enumerated().map { i, aux in
                var alts: [String] = partAlts.map { "\(aux) \($0)" }
                if let extraAux = auxAlts[i] {
                    for aa in extraAux {
                        alts.append("\(aa) \(partMain)")
                        for pa in partAlts { alts.append("\(aa) \(pa)") }
                    }
                }
                return ConjugationForm(f: "\(aux) \(partMain)", alt: alts.isEmpty ? nil : alts, irr: partObj.irr, note: nil, fmt: nil)
            }
        }

        // Condicional
        if verb.tenses["condicional"] == nil, let fut = verb.tenses["futur"], let f0 = fut.first ?? nil {
            let cEnds = ["ia", "ies", "ia", "íem", "íeu", "ien"]
            let base = f0.f.hasSuffix("é") ? String(f0.f.dropLast()) : f0.f
            let altBases = (f0.alt ?? []).map { $0.hasSuffix("é") ? String($0.dropLast()) : $0 }
            verb.tenses["condicional"] = cEnds.map { end in
                let alts = altBases.map { $0 + end }
                return ConjugationForm(f: base + end, alt: alts.isEmpty ? nil : alts, irr: f0.irr, note: nil, fmt: nil)
            }
        }

        if verb.tenses["indefinit"] == nil {
            verb.tenses["indefinit"] = buildCompound(["he", "has", "ha", "hem", "heu", "han"])
        }
        if verb.tenses["plusquamperfet"] == nil {
            verb.tenses["plusquamperfet"] = buildCompound(["havia", "havies", "havia", "havíem", "havíeu", "havien"])
        }
        if verb.tenses["condicional_perfet"] == nil {
            verb.tenses["condicional_perfet"] = buildCompound(["hauria", "hauries", "hauria", "hauríem", "hauríeu", "haurien"])
        }
        if verb.tenses["futur_perfet"] == nil {
            verb.tenses["futur_perfet"] = buildCompound(["hauré", "hauràs", "haurà", "haurem", "haureu", "hauran"])
        }
        if verb.tenses["perfet_subj"] == nil {
            verb.tenses["perfet_subj"] = buildCompound(["haja", "hages", "haja", "hàgem", "hàgeu", "hagen"], [3: ["haguem"], 4: ["hagueu"]])
        }
        if verb.tenses["plusquamperfet_subj"] == nil {
            verb.tenses["plusquamperfet_subj"] = buildCompound(
                ["haguera", "hagueres", "haguera", "haguérem", "haguéreu", "hagueren"],
                [0: ["hagués"], 1: ["haguesses"], 2: ["hagués"], 3: ["haguéssem"], 4: ["haguésseu"], 5: ["haguessen"]]
            )
        }
        if verb.tenses["imperatiu_neg"] == nil, let subj = verb.tenses["subjuntiu"], subj.count == 6 {
            var neg: [ConjugationForm?] = [nil]
            for idx in 1...5 {
                if let s = subj[idx] {
                    let alts = s.alt?.map { "no \($0)" }
                    neg.append(ConjugationForm(f: "no \(s.f)", alt: alts, irr: s.irr, note: nil, fmt: nil))
                } else {
                    neg.append(nil)
                }
            }
            verb.tenses["imperatiu_neg"] = neg
        }
    }

    static func expectedRegularWord(verb: Verb, tenseId: String, idx: Int) -> String {
        let inf = verb.infinitive
        let stem = inf.hasSuffix("ure") ? String(inf.dropLast(2)) : getStem(inf)
        let futBase = inf.hasSuffix("re") ? String(inf.dropLast(1)) : inf

        switch tenseId {
        case "gerundi":
            return stem + (verb.group == "ar" ? "ant" : (verb.group == "ir" ? "int" : "ent"))
        case "participi":
            return stem + (verb.group == "ar" ? "at" : (verb.group == "ir" ? "it" : "ut"))
        case "present":
            if verb.group == "ar" { return [stem+"e", stem+"es", stem+"a", stem+"em", stem+"eu", stem+"en"][idx] }
            if verb.group == "ir" { return [stem, stem+"es", stem, stem+"im", stem+"iu", stem+"en"][idx] }
            return [stem, stem+"s", stem, stem+"em", stem+"eu", stem+"en"][idx]
        case "imperfet":
            if verb.group == "ar" { return [stem+"ava", stem+"aves", stem+"ava", stem+"àvem", stem+"àveu", stem+"aven"][idx] }
            return [stem+"ia", stem+"ies", stem+"ia", stem+"íem", stem+"íeu", stem+"ien"][idx]
        case "futur":
            return [futBase+"é", futBase+"às", futBase+"à", futBase+"em", futBase+"eu", futBase+"an"][idx]
        case "condicional":
            return [futBase+"ia", futBase+"ies", futBase+"ia", futBase+"íem", futBase+"íeu", futBase+"ien"][idx]
        case "subjuntiu":
            if verb.group == "ar" { return [stem+"e", stem+"es", stem+"e", stem+"em", stem+"eu", stem+"en"][idx] }
            if verb.group == "ir" { return [stem+"a", stem+"es", stem+"a", stem+"im", stem+"iu", stem+"en"][idx] }
            return [stem+"a", stem+"es", stem+"a", stem+"em", stem+"eu", stem+"en"][idx]
        case "imperfet_subj_ra":
            if verb.group == "ar" { return [stem+"ara", stem+"ares", stem+"ara", stem+"àrem", stem+"àreu", stem+"aren"][idx] }
            if verb.group == "ir" { return [stem+"ira", stem+"ires", stem+"ira", stem+"írem", stem+"íreu", stem+"iren"][idx] }
            return [stem+"era", stem+"eres", stem+"era", stem+"érem", stem+"éreu", stem+"eren"][idx]
        case "imperfet_subj_se":
            if verb.group == "ar" { return [stem+"às", stem+"asses", stem+"às", stem+"àssem", stem+"àsseu", stem+"assen"][idx] }
            if verb.group == "ir" { return [stem+"ís", stem+"isses", stem+"ís", stem+"íssem", stem+"ísseu", stem+"issen"][idx] }
            return [stem+"és", stem+"esses", stem+"és", stem+"éssem", stem+"ésseu", stem+"essen"][idx]
        case "imperatiu":
            if verb.group == "ar" { return ["", stem+"a", stem+"e", stem+"em", stem+"eu", stem+"en"][idx] }
            if verb.group == "ir" { return ["", stem, stem+"a", stem+"im", stem+"iu", stem+"en"][idx] }
            return ["", stem, stem+"a", stem+"em", stem+"eu", stem+"en"][idx]
        default:
            return ""
        }
    }

    static func attributedForm(verb: Verb, tenseId: String, idx: Int, item: ConjugationForm, normalColor: Color) -> AttributedString {
        var result = AttributedString()

        func appendSeg(_ str: String, isIrr: Bool) {
            guard !str.isEmpty else { return }
            var seg = AttributedString(str)
            seg.foregroundColor = isIrr ? Theme.irr : normalColor
            result.append(seg)
        }

        if !item.irr {
            appendSeg(item.f, isIrr: false)
            return result
        }

        func highlightWord(_ actual: String, _ expected: String, forceFullZero: Bool) {
            let aChars = Array(actual)
            let aLow = Array(actual.lowercased())
            let eLow = Array(expected.lowercased())

            if eLow.isEmpty || aLow == eLow {
                appendSeg(actual, isIrr: true)
                return
            }

            var p = 0
            while p < aLow.count && p < eLow.count && aLow[p] == eLow[p] { p += 1 }
            if p == 0 && forceFullZero && aChars.count <= 4 {
                appendSeg(actual, isIrr: true)
                return
            }

            var s = 0
            while s < (aLow.count - p) && s < (eLow.count - p) && aLow[aLow.count - 1 - s] == eLow[eLow.count - 1 - s] {
                s += 1
            }

            if p + s < aChars.count {
                appendSeg(String(aChars[0..<p]), isIrr: false)
                appendSeg(String(aChars[p..<(aChars.count - s)]), isIrr: true)
                appendSeg(String(aChars[(aChars.count - s)..<aChars.count]), isIrr: false)
                return
            }

            if p > 0 && s > 0 {
                let left = max(0, p - 1)
                let right = min(aChars.count, p + 1)
                appendSeg(String(aChars[0..<left]), isIrr: false)
                appendSeg(String(aChars[left..<right]), isIrr: true)
                appendSeg(String(aChars[right..<aChars.count]), isIrr: false)
                return
            }

            if aChars.count <= 2 {
                appendSeg(actual, isIrr: true)
            } else {
                appendSeg(String(aChars.dropLast()), isIrr: false)
                appendSeg(String(aChars.suffix(1)), isIrr: true)
            }
        }

        if tenseId == "imperatiu_neg", item.f.hasPrefix("no ") {
            appendSeg("no ", isIrr: false)
            let subWord = String(item.f.dropFirst(3))
            highlightWord(subWord, expectedRegularWord(verb: verb, tenseId: "subjuntiu", idx: idx), forceFullZero: false)
            return result
        }

        let compounds: Set<String> = ["indefinit", "plusquamperfet", "condicional_perfet", "futur_perfet", "perfet_subj", "plusquamperfet_subj"]
        if compounds.contains(tenseId), let spaceIdx = item.f.lastIndex(of: " ") {
            let aux = String(item.f[...spaceIdx])
            let part = String(item.f[item.f.index(after: spaceIdx)...])
            appendSeg(aux, isIrr: false)
            if part.count <= 4 {
                appendSeg(part, isIrr: true)
            } else {
                highlightWord(part, expectedRegularWord(verb: verb, tenseId: "participi", idx: 0), forceFullZero: false)
            }
            return result
        }

        highlightWord(item.f, expectedRegularWord(verb: verb, tenseId: tenseId, idx: idx), forceFullZero: tenseId == "present" || tenseId == "imperatiu")
        return result
    }
}
