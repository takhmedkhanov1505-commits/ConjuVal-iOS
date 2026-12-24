import SwiftUI

struct VerbsListView: View {
    @EnvironmentObject var app: AppState
    @State private var query: String = ""
    private var dark: Bool { app.data.isDark }

    private var filtered: [Verb] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return app.verbs }
        return app.verbs.filter { v in
            v.infinitive.lowercased().contains(q) ||
            (v.altInfinitive?.lowercased().contains(q) ?? false) ||
            v.ru.lowercased().contains(q) ||
            v.es.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { verb in
                let excluded = app.data.excludedVerbs.contains(verb.id)
                NavigationLink {
                    VerbDetailView(verb: verb, initialTenseId: "present")
                } label: {
                    HStack {
                        Text(verb.displayTitle)
                            .font(Theme.font(16.5, weight: .semibold))
                            .foregroundStyle(Theme.text(dark))
                        Spacer()
                        Text(verb.ru)
                            .font(Theme.font(15))
                            .foregroundStyle(Theme.textSec(dark))
                            .lineLimit(1)
                    }
                    .opacity(excluded ? 0.45 : 1.0)
                    .padding(.vertical, 3)
                }
                .listRowBackground(Theme.surface(dark))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg(dark))
            .navigationTitle("Глаголы")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Поиск")
        }
    }
}

struct VerbDetailView: View {
    @EnvironmentObject var app: AppState
    let verb: Verb
    let initialTenseId: String

    @State private var moodGroup: String = "indicatiu"
    @State private var collapsedSections: Set<String> = []
    @State private var visibleTips: Set<String> = []
    @State private var expandedNotes: Set<String> = []

    private var dark: Bool { app.data.isDark }

    var body: some View {
        VStack(spacing: 0) {
            // Segmented control: Изъявительное | Сослагательное | Прочие
            Picker("Наклонение", selection: $moodGroup) {
                Text("Изъявительное").tag("indicatiu")
                Text("Сослагательное").tag("subjuntiu")
                Text("Прочие").tag("altres")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Theme.bg(dark))

            List {
                // Top Translation & Practice Toggle
                Section {
                    HStack(spacing: 10) {
                        Text("🇷🇺").font(.system(size: 19))
                        Text(verb.ru)
                            .font(Theme.font(16.5, weight: .semibold))
                            .foregroundStyle(Theme.text(dark))
                    }
                    .listRowBackground(Theme.surface(dark))

                    Toggle(isOn: Binding(
                        get: { !app.data.excludedVerbs.contains(verb.id) },
                        set: { include in
                            if include { app.data.excludedVerbs.remove(verb.id) }
                            else { app.data.excludedVerbs.insert(verb.id) }
                            app.save()
                            if !include, app.currentCard?.verbId == verb.id {
                                app.pickNextCard(pushHistory: false)
                            }
                        }
                    )) {
                        Text("Включён в практику")
                            .font(Theme.font(16))
                            .foregroundStyle(Theme.text(dark))
                    }
                    .tint(Theme.accent)
                    .listRowBackground(Theme.surface(dark))
                } footer: {
                    Text("Нажмите на форму глагола, чтобы проговорить.\nПроведите по ней влево, чтобы убрать её из практики.")
                        .font(Theme.font(13))
                        .foregroundStyle(Theme.textSec(dark))
                        .padding(.vertical, 4)
                }

                // Non-finite forms in "Прочие"
                if moodGroup == "altres" {
                    nonFiniteSection
                }

                // Tense Sections
                ForEach(TenseInfo.all.filter { $0.moodGroup == moodGroup }) { tense in
                    if let list = verb.tenses[tense.id] {
                        tenseSection(tense: tense, list: list)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg(dark))
        }
        .background(Theme.bg(dark))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    app.speak(verb.infinitive)
                } label: {
                    HStack(spacing: 6) {
                        Text(verb.displayTitle)
                            .font(Theme.font(17.5, weight: .semibold))
                            .foregroundStyle(Theme.text(dark))
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 14.5))
                            .foregroundStyle(Theme.textSec(dark))
                    }
                }
            }
        }
        .onAppear {
            if let matched = TenseInfo.all.first(where: { $0.id == initialTenseId }) {
                moodGroup = matched.moodGroup
            }
        }
    }

    private var nonFiniteSection: some View {
        let collapsed = collapsedSections.contains("nonFinite")
        return Section {
            if !collapsed {
                if let g = verb.gerundi {
                    nonFiniteRow(label: "Gerundi", key: "gerundi", item: g)
                }
                if let p = verb.participi {
                    nonFiniteRow(label: "Participi", key: "participi", item: p)
                }
            }
        } header: {
            sectionHeader(id: "nonFinite", title: "НЕЛИЧНЫЕ ФОРМЫ", hasTip: false)
        }
    }

    private func nonFiniteRow(label: String, key: String, item: ConjugationForm) -> some View {
        Button {
            app.speak(item.f)
        } label: {
            HStack {
                Text(label)
                    .font(Theme.font(16))
                    .foregroundStyle(Theme.textSec(dark))
                Spacer()
                Text(VerbBuilder.attributedForm(verb: verb, tenseId: key, idx: 0, item: item, normalColor: Theme.text(dark)))
                    .font(Theme.font(17, weight: .medium))
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.surface(dark))
    }

    private func tenseSection(tense: TenseInfo, list: [ConjugationForm?]) -> some View {
        let collapsed = collapsedSections.contains(tense.id)
        let showTip = visibleTips.contains(tense.id)
        let isImperative = tense.id == "imperatiu" || tense.id == "imperatiu_neg"

        return Section {
            if !collapsed {
                if showTip {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tense.tip)
                            .font(Theme.font(13.5))
                            .foregroundStyle(Theme.textSec(dark))
                        if !tense.example.isEmpty {
                            Text(tense.example)
                                .font(Theme.font(13.5))
                                .italic()
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.bg(dark))
                }

                ForEach(0..<6, id: \.self) { idx in
                    let item = idx < list.count ? list[idx] : nil
                    let pText = pronounText(idx: idx, isImperative: isImperative)

                    if let item = item {
                        let fKey = "\(verb.id):\(tense.id):\(idx)"
                        let isExcluded = app.data.excludedForms.contains(fKey)
                        let isExpanded = expandedNotes.contains(fKey)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        if isExpanded { expandedNotes.remove(fKey) }
                                        else { expandedNotes.insert(fKey) }
                                    }
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(isExpanded ? Theme.accent : Theme.textMuted(dark))
                                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                                        Text(pText)
                                            .font(Theme.font(16))
                                            .foregroundStyle(Theme.textSec(dark))
                                            .strikethrough(isExcluded)
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                Button {
                                    app.speak(item.f)
                                } label: {
                                    Text(VerbBuilder.attributedForm(verb: verb, tenseId: tense.id, idx: idx, item: item, normalColor: Theme.text(dark)))
                                        .font(Theme.font(17, weight: .medium))
                                        .strikethrough(isExcluded)
                                }
                                .buttonStyle(.plain)
                            }

                            if isExpanded {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.note ?? verb.note)
                                        .font(Theme.font(13.5))
                                        .foregroundStyle(Theme.textSec(dark))
                                    if let alts = item.alt, !alts.isEmpty {
                                        Text("Допустимые формы AVL: \(alts.joined(separator: ", "))")
                                            .font(Theme.font(13.5, weight: .medium))
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                                .padding(.leading, 18)
                                .padding(.top, 2)
                            }
                        }
                        .opacity(isExcluded ? 0.38 : 1.0)
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.surface(dark))
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button {
                                if isExcluded { app.data.excludedForms.remove(fKey) }
                                else { app.data.excludedForms.insert(fKey) }
                                app.save()
                                if app.currentCard?.key == fKey {
                                    app.pickNextCard(pushHistory: false)
                                }
                            } label: {
                                Label(isExcluded ? "Вернуть" : "Скрыть", systemImage: isExcluded ? "eye" : "eye.slash")
                            }
                            .tint(isExcluded ? Theme.success : Theme.error)
                        }
                    } else if isImperative && idx == 0 {
                        HStack {
                            Text("jo")
                                .font(Theme.font(16))
                                .foregroundStyle(Theme.textSec(dark))
                                .padding(.leading, 18)
                            Spacer()
                            Text("-")
                                .font(Theme.font(17))
                                .foregroundStyle(Theme.textSec(dark))
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.surface(dark))
                    }
                }
            }
        } header: {
            sectionHeader(id: tense.id, title: tense.tableHeader, hasTip: true)
        }
    }

    private func sectionHeader(id: String, title: String, hasTip: Bool) -> some View {
        let collapsed = collapsedSections.contains(id)
        return HStack {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if collapsed { collapsedSections.remove(id) }
                    else { collapsedSections.insert(id) }
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .rotationEffect(.degrees(collapsed ? -90 : 0))
                    Text(title)
                        .font(Theme.font(12.5, weight: .medium))
                }
                .foregroundStyle(Theme.textSec(dark))
            }
            .buttonStyle(.plain)

            Spacer()

            if hasTip {
                Button {
                    collapsedSections.remove(id)
                    if visibleTips.contains(id) { visibleTips.remove(id) }
                    else { visibleTips.insert(id) }
                } label: {
                    Text("?")
                        .font(Theme.font(12, weight: .bold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 20, height: 20)
                        .overlay(Circle().stroke(Theme.accent, lineWidth: 1.4))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
        .background(Theme.cardBg(dark))
    }

    private func pronounText(idx: Int, isImperative: Bool) -> String {
        if isImperative {
            if idx == 2 { return "vosté" }
            if idx == 5 { return "vostés" }
        }
        return PronounInfo.all[idx].tableLabel
    }
}
