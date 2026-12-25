import SwiftUI
import UIKit

@main
struct ConjuValApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(appState)
                .preferredColorScheme(appState.data.isDark ? .dark : .light)
        }
    }
}

// MARK: - Custom 3-Tab Bar
enum AppTab: Int, CaseIterable {
    case practice = 0
    case verbs = 1
    case settings = 2

    var title: String {
        switch self {
        case .practice: return "Практика"
        case .verbs: return "Глаголы"
        case .settings: return "Настройки"
        }
    }
}

/// Заполняет только нижние углы под скруглённым контентом цветом TabBar, не трогая верхний Safe Area
struct BottomCornerMask: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var outer = Path(rect)
        let innerExtended = CGRect(
            x: rect.minX,
            y: rect.minY - radius * 2,
            width: rect.width,
            height: rect.height + radius * 2
        )
        let rounded = UIBezierPath(
            roundedRect: innerExtended,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        outer.addPath(Path(rounded.cgPath))
        return outer
    }
}

struct MainTabView: View {
    @EnvironmentObject var app: AppState
    @State private var selectedTab: AppTab = .practice

    private var dark: Bool { app.data.isDark }
    private var barBg: Color { dark ? Color(hex: "22242b") : Color(hex: "f7f7f9") }
    private var pageTopBg: Color {
        if !dark { return Color(hex: "f2f2f7") }
        return selectedTab == .practice ? Color(hex: "191b20") : Color.black
    }
    private var inactiveColor: Color { dark ? Color(hex: "80838e") : Color(hex: "8a8d98") }
    private var activeColor: Color { Color(hex: "e5811f") }

    var body: some View {
        ZStack(alignment: .top) {
            // Единый фон верхнего Safe Area без серой полосы
            pageTopBg.ignoresSafeArea()

            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    Group {
                        switch selectedTab {
                        case .practice:
                            PracticeView()
                        case .verbs:
                            VerbsListView()
                        case .settings:
                            SettingsView()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if dark {
                        BottomCornerMask(radius: 24)
                            .fill(barBg, style: FillStyle(eoFill: true))
                            .frame(height: 24)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Flat 3-button TabBar
                HStack(spacing: 0) {
                    ForEach(AppTab.allCases, id: \.rawValue) { tab in
                        let isSelected = selectedTab == tab
                        let tint = isSelected ? activeColor : inactiveColor

                        Button {
                            if selectedTab != tab {
                                selectedTab = tab
                                app.hapticLight()
                            }
                        } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    switch tab {
                                    case .practice:
                                        TabCatIcon(color: tint)
                                    case .verbs:
                                        TabVerbsListIcon(color: tint)
                                    case .settings:
                                        TabGearIcon(color: tint)
                                    }
                                }
                                .frame(width: 28, height: 26)

                                Text(tab.title)
                                    .font(Theme.font(10.5, weight: .medium))
                                    .foregroundStyle(tint)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                            .padding(.bottom, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .background(barBg.ignoresSafeArea(edges: .bottom))
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

// MARK: - 3 Custom Vector Tab Icons
struct TabCatIcon: View {
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let lw: CGFloat = 1.9

            var head = Path()
            head.move(to: CGPoint(x: w * 0.16, y: h * 0.48))
            head.addLine(to: CGPoint(x: w * 0.16, y: h * 0.13))
            head.addLine(to: CGPoint(x: w * 0.36, y: h * 0.27))
            head.addQuadCurve(
                to: CGPoint(x: w * 0.64, y: h * 0.27),
                control: CGPoint(x: w * 0.50, y: h * 0.24)
            )
            head.addLine(to: CGPoint(x: w * 0.84, y: h * 0.13))
            head.addLine(to: CGPoint(x: w * 0.84, y: h * 0.48))
            head.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.90),
                control1: CGPoint(x: w * 0.84, y: h * 0.76),
                control2: CGPoint(x: w * 0.69, y: h * 0.90)
            )
            head.addCurve(
                to: CGPoint(x: w * 0.16, y: h * 0.48),
                control1: CGPoint(x: w * 0.31, y: h * 0.90),
                control2: CGPoint(x: w * 0.16, y: h * 0.76)
            )
            head.closeSubpath()

            ctx.stroke(head, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))

            let eyeR: CGFloat = 1.55
            let leftEye = CGRect(x: w * 0.35 - eyeR, y: h * 0.50 - eyeR, width: eyeR * 2, height: eyeR * 2)
            let rightEye = CGRect(x: w * 0.65 - eyeR, y: h * 0.50 - eyeR, width: eyeR * 2, height: eyeR * 2)
            ctx.fill(Path(ellipseIn: leftEye), with: .color(color))
            ctx.fill(Path(ellipseIn: rightEye), with: .color(color))

            var mouth = Path()
            let my = h * 0.67
            mouth.move(to: CGPoint(x: w * 0.37, y: my))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.50, y: my - 1.2), control: CGPoint(x: w * 0.435, y: my + 3.4))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.63, y: my), control: CGPoint(x: w * 0.565, y: my + 3.4))
            ctx.stroke(mouth, with: .color(color), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
        }
    }
}

struct TabVerbsListIcon: View {
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let lw: CGFloat = 1.85

            let box = CGRect(x: w * 0.16, y: h * 0.13, width: w * 0.68, height: h * 0.74)
            ctx.stroke(Path(roundedRect: box, cornerRadius: 3.6), with: .color(color), style: StrokeStyle(lineWidth: lw))

            let rowsY: [CGFloat] = [h * 0.33, h * 0.50, h * 0.67]
            for ry in rowsY {
                let dot = CGRect(x: w * 0.28 - 1.25, y: ry - 1.25, width: 2.5, height: 2.5)
                ctx.fill(Path(ellipseIn: dot), with: .color(color))

                var line = Path()
                line.move(to: CGPoint(x: w * 0.40, y: ry))
                line.addLine(to: CGPoint(x: w * 0.71, y: ry))
                ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            }
        }
    }
}

struct TabGearIcon: View {
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let c = CGPoint(x: w * 0.5, y: h * 0.5)
            let rOuter = min(w, h) * 0.42
            let rRoot = min(w, h) * 0.31
            let lw: CGFloat = 1.75
            let teeth = 8

            var gear = Path()
            for i in 0..<teeth {
                let base = Double(i) * (2.0 * .pi / Double(teeth))
                let step = (2.0 * .pi / Double(teeth))
                let a1 = base - step * 0.22
                let a2 = base - step * 0.13
                let a3 = base + step * 0.13
                let a4 = base + step * 0.22

                let p1 = CGPoint(x: c.x + CGFloat(cos(a1)) * rRoot, y: c.y + CGFloat(sin(a1)) * rRoot)
                let p2 = CGPoint(x: c.x + CGFloat(cos(a2)) * rOuter, y: c.y + CGFloat(sin(a2)) * rOuter)
                let p3 = CGPoint(x: c.x + CGFloat(cos(a3)) * rOuter, y: c.y + CGFloat(sin(a3)) * rOuter)
                let p4 = CGPoint(x: c.x + CGFloat(cos(a4)) * rRoot, y: c.y + CGFloat(sin(a4)) * rRoot)

                if i == 0 { gear.move(to: p1) } else { gear.addLine(to: p1) }
                gear.addLine(to: p2)
                gear.addLine(to: p3)
                gear.addLine(to: p4)

                let nextA1 = Double(i + 1) * step - step * 0.22
                gear.addArc(center: c, radius: rRoot, startAngle: .radians(a4), endAngle: .radians(nextA1), clockwise: false)
            }
            gear.closeSubpath()
            ctx.stroke(gear, with: .color(color), style: StrokeStyle(lineWidth: lw, lineJoin: .round))

            let holeR = min(w, h) * 0.14
            let hole = CGRect(x: c.x - holeR, y: c.y - holeR, width: holeR * 2, height: holeR * 2)
            ctx.stroke(Path(ellipseIn: hole), with: .color(color), style: StrokeStyle(lineWidth: lw))
        }
    }
}

// MARK: - Settings Screen
struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @State private var confirmReset = false
    private var dark: Bool { app.data.isDark }

    private var displaySummary: String {
        switch app.data.displayMode {
        case "hide-translation": return "Без перевода"
        case "hide-infinitive": return "Без инфинитива"
        default: return "Оба"
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Основное") {
                    HStack {
                        Text("Оформление")
                        Spacer()
                        Picker("", selection: Binding(
                            get: { app.data.isDark },
                            set: { val in app.data.isDark = val; app.save() }
                        )) {
                            Text("Тёмная").tag(true)
                            Text("Светлая").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 165)
                    }

                    HStack {
                        Text("Ежедневная цель")
                        Spacer()
                        Picker("", selection: Binding(
                            get: { app.data.dailyGoal },
                            set: { val in app.data.dailyGoal = val; app.save() }
                        )) {
                            Text("20").tag(20)
                            Text("50").tag(50)
                            Text("100").tag(100)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 165)
                    }

                    Toggle("Звук", isOn: Binding(
                        get: { app.data.soundEnabled },
                        set: { val in app.data.soundEnabled = val; app.save() }
                    ))
                    .tint(Theme.accent)
                }

                Section("Практика спряжений") {
                    NavigationLink {
                        TensesSettingsView()
                    } label: {
                        HStack {
                            Text("Времена")
                            Spacer()
                            Text("\(app.activeTenses.count) из \(TenseInfo.all.count)")
                                .foregroundStyle(Theme.textSec(dark))
                        }
                    }

                    NavigationLink {
                        VerbFiltersSettingsView()
                    } label: {
                        HStack {
                            Text("Фильтры глаголов")
                            Spacer()
                            Text("\(app.filteredVerbs.count) гл.")
                                .foregroundStyle(Theme.textSec(dark))
                        }
                    }

                    NavigationLink {
                        DisplayModeSettingsView()
                    } label: {
                        HStack {
                            Text("Переводы и инфинитивы")
                            Spacer()
                            Text(displaySummary)
                                .foregroundStyle(Theme.textSec(dark))
                        }
                    }
                }

                Section("Статистика") {
                    HStack {
                        Text("Серия без ошибок")
                        Spacer()
                        Text("\(app.data.streak)")
                            .foregroundStyle(Theme.textSec(dark))
                    }
                    HStack {
                        Text("Выучено глаголов")
                        Spacer()
                        Text("\(app.learnedVerbsCount) / \(app.verbs.count)")
                            .foregroundStyle(Theme.textSec(dark))
                    }
                }

                Section {
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Text("Сбросить прогресс")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background((dark ? Color.black : Color(hex: "f2f2f7")).ignoresSafeArea())
            .toolbarBackground(dark ? Color.black : Color(hex: "f2f2f7"), for: .navigationBar)
            .navigationTitle("Настройки")
            .alert("Сбросить прогресс?", isPresented: $confirmReset) {
                Button("Отмена", role: .cancel) {}
                Button("Сбросить", role: .destructive) {
                    app.resetProgress()
                }
            } message: {
                Text("Вся статистика и веса повторений карточек будут обнулены.")
            }
        }
    }
}

struct TensesSettingsView: View {
    @EnvironmentObject var app: AppState

    private let groups: [(id: String, title: String)] = [
        ("indicatiu", "Изъявительное наклонение (Indicatiu)"),
        ("subjuntiu", "Сослагательное наклонение (Subjuntiu)"),
        ("altres", "Повелительное наклонение (Imperatiu)")
    ]

    var body: some View {
        List {
            ForEach(groups, id: \.id) { grp in
                Section(grp.title) {
                    ForEach(TenseInfo.all.filter { $0.moodGroup == grp.id }) { tense in
                        Toggle(isOn: Binding(
                            get: { app.data.enabledTenses[tense.id] == true },
                            set: { val in
                                app.data.enabledTenses[tense.id] = val
                                app.save()
                                app.pickNextCard(pushHistory: false)
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tense.name)
                                Text(tense.example)
                                    .font(.caption)
                                    .italic()
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(Theme.accent)
                    }
                }
            }
        }
        .navigationTitle("Времена")
    }
}

struct VerbFiltersSettingsView: View {
    @EnvironmentObject var app: AppState

    private let subtypes: [(key: String, label: String, ex: String)] = [
        ("regular", "Правильные", "parlar, donar, posar, sentir"),
        ("ortho", "С орфографическим чередованием", "menjar (j→g), començar (ç→c), buscar (c→qu)"),
        ("inchoative", "Инхоативные на -IR (-isc / -ix)", "llegir → llegisc, servir → servisc"),
        ("irregular", "Неправильные", "ser, estar, anar, fer, poder, tindre, eixir")
    ]

    private let groups: [(key: String, label: String, ex: String)] = [
        ("ar", "1-е спряжение (-AR)", "parlar, donar, estar, anar"),
        ("er", "2-е спряжение (-ER / -RE)", "ser, fer, poder, tindre, vore, prendre"),
        ("ir", "3-е спряжение (-IR)", "dir, sentir, llegir, servir, eixir")
    ]

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Доступно глаголов").fontWeight(.semibold)
                        Text("по выбранным фильтрам").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(app.filteredVerbs.count)")
                        .font(.title3.bold())
                        .foregroundStyle(Theme.accent)
                }
            }

            Section("Типы глаголов") {
                ForEach(subtypes, id: \.key) { tp in
                    Toggle(isOn: Binding(
                        get: { app.data.enabledSubtypes[tp.key] == true },
                        set: { val in
                            app.data.enabledSubtypes[tp.key] = val
                            app.save()
                            app.pickNextCard(pushHistory: false)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tp.label)
                            Text(tp.ex).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                }
            }

            Section("Спряжения (окончания)") {
                ForEach(groups, id: \.key) { g in
                    Toggle(isOn: Binding(
                        get: { app.data.enabledGroups[g.key] == true },
                        set: { val in
                            app.data.enabledGroups[g.key] = val
                            app.save()
                            app.pickNextCard(pushHistory: false)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g.label)
                            Text(g.ex).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                }
            }

            Section("Местоимения") {
                ForEach(PronounInfo.all) { p in
                    Toggle(isOn: Binding(
                        get: { app.data.enabledPronouns[p.idx] },
                        set: { val in
                            app.data.enabledPronouns[p.idx] = val
                            app.save()
                            app.pickNextCard(pushHistory: false)
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.tableLabel)
                            Text(p.example).font(.caption).italic().foregroundStyle(.secondary)
                        }
                    }
                    .tint(Theme.accent)
                }
            }
        }
        .navigationTitle("Фильтры глаголов")
    }
}

struct DisplayModeSettingsView: View {
    @EnvironmentObject var app: AppState

    private let modes: [(key: String, label: String)] = [
        ("both", "Показывать перевод и инфинитив"),
        ("hide-translation", "Скрывать перевод"),
        ("hide-infinitive", "Скрывать валенсийский инфинитив")
    ]

    var body: some View {
        List {
            ForEach(modes, id: \.key) { m in
                Button {
                    app.data.displayMode = m.key
                    app.save()
                } label: {
                    HStack {
                        Text(m.label).foregroundStyle(.primary)
                        Spacer()
                        if app.data.displayMode == m.key {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Theme.accent)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .navigationTitle("Переводы и инфинитивы")
    }
}
