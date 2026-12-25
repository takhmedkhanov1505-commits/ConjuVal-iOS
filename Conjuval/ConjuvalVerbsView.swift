import SwiftUI

struct VerbsListView: View {
    @EnvironmentObject var app: AppState
    @State private var query: String = ""
    private var dark: Bool { app.data.isDark }

    private var listBg: Color { dark ? Color.black : Color(hex: "f2f2f7") }
    private var cellBg: Color { dark ? Color.black : Color.white }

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
            ZStack {
                listBg.ignoresSafeArea()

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
                    .listRowBackground(cellBg)
                    .listRowSeparatorTint(dark ? Color.white.opacity(0.14) : Color.black.opacity(0.12))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .toolbarBackground(listBg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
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

    // Чистый чёрный фон (#000000) и ячейки (#1c1c1e) как в Настройках и оригинале
    private var bandBg: Color { dark ? Color.black : Color(hex: "f2f2f7") }
    private var rowBg: Color { dark ? Color(hex: "1c1c1e") : Color.white }
    private var rowDivider: Color { dark ? Color.white.opacity(0.1) : Color.black.opacity(0.09) }
    private var bandDivider: Color { dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07) }

    private var currentTenses: [TenseInfo] {
        TenseInfo.all.filter { $0.moodGroup == moodGroup }
    }

    var body: some View {
        ZStack {
            bandBg.ignoresSafeArea()

            List {
                // 1. Переключатель наклонений внутри списка (уезжает вверх при скролле)
                Picker("Наклонение", selection: $moodGroup) {
                    Text("Изъявительное").tag("indicatiu")
                    Text("Сослагательное").tag("subjuntiu")
                    Text("Прочие").tag("altres")
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 14, trailing: 16))
                .listRowBackground(bandBg)
                .listRowSeparator(.hidden)

                // 2. Перевод глагола
                HStack(spacing: 10) {
                    Text("🇷🇺")
                        .font(.system(size: 19))
                    Text(verb.ru)
                        .font(Theme.font(16.5, weight: .semibold))
                        .foregroundStyle(Theme.text(dark))
                    Spacer()
                }
                .listRowInsets(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 16))
                .listRowBackground(rowSurface(showBottomDivider: true, insetLeading: 16))
                .listRowSeparator(.hidden)

                // 3. Тумблер участия глагола в практике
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
                .listRowInsets(EdgeInsets(top: 9, leading: 16, bottom: 9, trailing: 16))
                .listRowBackground(rowSurface(showBottomDivider: false, insetLeading: 0))
                .listRowSeparator(.hidden)

                // 4. Подсказка под тумблером
                Text("Нажмите на форму глагола, чтобы проговорить.\nПроведите по ней влево, чтобы убрать её из практики.")
                    .font(Theme.font(13))
                    .foregroundStyle(Theme.textSec(dark))
                    .lineSpacing(2)
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 12, trailing: 16))
                    .listRowBackground(bandSurface())
                    .listRowSeparator(.hidden)

                // 5. Неличные формы (во вкладке «Прочие»)
                if moodGroup == "altres" {
                    tenseHeaderRow(id: "nonFinite", title: "НЕЛИЧНЫЕ ФОРМЫ", hasTip: false)

                    if !collapsedSections.contains("nonFinite") {
                        if let g = verb.gerundi {
                            nonFiniteRow(label: "Gerundi", key: "gerundi", item: g, isLast: verb.participi == nil)
                        }
                        if let p = verb.participi {
                            nonFiniteRow(label: "Participi", key: "participi", item: p, isLast: true)
                        }
                    }
                }

                // 6. Секции времён
                ForEach(currentTenses) { tense in
                    if let list = verb.tenses[tense.id] {
                        tenseHeaderRow(id: tense.id, title: tense.tableHeader, hasTip: true)
                            .id("hdr_\(tense.id)")

                        if !collapsedSections.contains(tense.id) {
                            if visibleTips.contains(tense.id) {
                                tenseTipRow(tense: tense)
                                    .id("tip_\(tense.id)")
                            }

                            let isImperative = tense.id == "imperatiu" || tense.id == "imperatiu_neg"
                            ForEach(0..<6, id: \.self) { idx in
                                conjugationRow(tense: tense, list: list, idx: idx, isImperative: isImperative)
                                    .id("\(verb.id):\(tense.id):\(idx)")
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, 1)
            .scrollContentBackground(.hidden)
        }
        .toolbarBackground(bandBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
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

    // MARK: - Backgrounds
    private func rowSurface(showBottomDivider: Bool, insetLeading: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            rowBg
            if showBottomDivider {
                Rectangle()
                    .fill(rowDivider)
                    .frame(height: 0.5)
                    .padding(.leading, insetLeading)
            }
        }
    }

    private func bandSurface() -> some View {
        ZStack(alignment: .bottom) {
            bandBg
            Rectangle()
                .fill(bandDivider)
                .frame(height: 0.5)
        }
    }

    // MARK: - Tense Header Band
    private func tenseHeaderRow(id: String, title: String, hasTip: Bool) -> some View {
        let collapsed = collapsedSections.contains(id)

        return HStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if collapsed { collapsedSections.remove(id) }
                    else { collapsedSections.insert(id) }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(collapsed ? -90 : 0))
                    Text(title)
                        .font(Theme.font(12.5, weight: .medium))
                        .tracking(0.3)
                    Spacer()
                }
                .foregroundStyle(Theme.textSec(dark))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if hasTip {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        collapsedSections.remove(id)
                        if visibleTips.contains(id) { visibleTips.remove(id) }
                        else { visibleTips.insert(id) }
                    }
                } label: {
                    Text("?")
                        .font(Theme.font(12, weight: .bold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 20, height: 20)
                        .overlay(Circle().stroke(Theme.accent, lineWidth: 1.3))
                        .frame(width: 34, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 36)
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 10))
        .listRowBackground(bandSurface())
        .listRowSeparator(.hidden)
    }

    private func tenseTipRow(tense: TenseInfo) -> some View {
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
        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        .listRowBackground(bandSurface())
        .listRowSeparator(.hidden)
    }

    private func nonFiniteRow(label: String, key: String, item: ConjugationForm, isLast: Bool) -> some View {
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 16))
        .listRowBackground(rowSurface(showBottomDivider: !isLast, insetLeading: 16))
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private func conjugationRow(tense: TenseInfo, list: [ConjugationForm?], idx: Int, isImperative: Bool) -> some View {
        let item = idx < list.count ? list[idx] : nil
        let pText = pronounText(idx: idx, isImperative: isImperative)
        let isLast = idx == 5

        if let item = item {
            let fKey = "\(verb.id):\(tense.id):\(idx)"
            let isExcluded = app.data.excludedForms.contains(fKey)
            let isExpanded = expandedNotes.contains(fKey)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if isExpanded { expandedNotes.remove(fKey) }
                            else { expandedNotes.insert(fKey) }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isExpanded ? Theme.accent : Theme.textMuted(dark))
                                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            Text(pText)
                                .font(Theme.font(16))
                                .foregroundStyle(Theme.textSec(dark))
                                .strikethrough(isExcluded)
                            Spacer(minLength: 8)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        app.speak(item.f)
                    } label: {
                        Text(VerbBuilder.attributedForm(verb: verb, tenseId: tense.id, idx: idx, item: item, normalColor: Theme.text(dark)))
                            .font(Theme.font(17, weight: .medium))
                            .strikethrough(isExcluded)
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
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
                    .padding(.leading, 19)
                    .padding(.top, 2)
                }
            }
            .opacity(isExcluded ? 0.38 : 1.0)
            .listRowInsets(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 16))
            .listRowBackground(rowSurface(showBottomDivider: !isLast, insetLeading: 16))
            .listRowSeparator(.hidden)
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
                    .padding(.leading, 19)
                Spacer()
                Text("-")
                    .font(Theme.font(17))
                    .foregroundStyle(Theme.textSec(dark))
            }
            .listRowInsets(EdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 16))
            .listRowBackground(rowSurface(showBottomDivider: true, insetLeading: 16))
            .listRowSeparator(.hidden)
        }
    }

    private func pronounText(idx: Int, isImperative: Bool) -> String {
        if isImperative {
            if idx == 2 { return "vosté" }
            if idx == 5 { return "vostés" }
        }
        return PronounInfo.all[idx].tableLabel
    }
}
