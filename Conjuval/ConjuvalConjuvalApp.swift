import SwiftUI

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

struct MainTabView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        TabView {
            PracticeView()
                .tabItem {
                    Label("Практика", systemImage: "graduationcap")
                }

            VerbsListView()
                .tabItem {
                    Label("Глаголы", systemImage: "list.bullet.rectangle")
                }

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "gearshape")
                }
        }
        .tint(Theme.accent)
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
