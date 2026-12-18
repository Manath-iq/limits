import SwiftUI
import LimitsCore

private let accent = Color.primary

struct Panel: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.settings ? "Настройки" : "Limits").font(.system(size: 21, weight: .semibold, design: .rounded))
                    Text(store.settings ? "Только то, что нужно" : "Осталось для работы").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                if store.refreshing { ProgressView().controlSize(.small).accessibilityLabel("Обновляем лимиты") }
                Button { store.settings.toggle() } label: {
                    Image(systemName: store.settings ? "checkmark" : "slider.horizontal.3").font(.system(size: 14, weight: .medium)).frame(width: 30, height: 30)
                }.buttonStyle(.plain)
                    .help(store.settings ? "Готово" : "Настройки").accessibilityLabel(store.settings ? "Готово" : "Настройки")
            }.padding(20)
            if store.settings { settings } else { dashboard }
            Divider().opacity(0.5)
            HStack(spacing: 8) {
                Circle().fill(store.errors.isEmpty && store.lastUpdated != nil ? accent : Color.secondary).frame(width: 5, height: 5)
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    Text(store.refreshing ? "Обновляем…" : store.lastUpdated.map { "Проверено \(relative($0))" } ?? "Локальные подключения")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise").frame(width: 24, height: 24) }
                    .disabled(store.refreshing).help("Обновить").accessibilityLabel("Обновить лимиты")
                Menu {
                    Button("Обновить подключения") { store.refresh() }
                    Divider()
                    Button("Завершить Limits") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
                } label: { Image(systemName: "ellipsis").frame(width: 24, height: 24) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Действия")
            }.buttonStyle(.plain).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .frame(width: 364)
        .background(.regularMaterial)
    }
    private var dashboard: some View {
        ScrollView {
            VStack(spacing: 10) {
                if store.visible.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.bar.xaxis").font(.system(size: 30, weight: .light)).foregroundStyle(.secondary)
                        Text(store.accounts.isEmpty ? "Подключения не найдены" : "Всё скрыто").font(.headline)
                        Text(store.accounts.isEmpty ? "Войди в Codex или OpenCode на этом Mac, затем нажми «Обновить»." : "Включи нужные аккаунты в настройках.")
                            .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("Настройки") { store.settings = true }.buttonStyle(.bordered)
                    }.frame(maxWidth: .infinity).padding(.vertical, 34)
                }
                ForEach(store.visible) { account in
                    AccountCard(account: account, usage: store.usage[account.id], error: store.errors[account.id], pinned: store.pinned.contains(account.id)) {
                        store.setPinned(account.id, !store.pinned.contains(account.id))
                    }
                }
                ForEach(store.warnings, id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }
            }.padding(.horizontal, 14).padding(.bottom, 14)
        }.scrollIndicators(.hidden)
            .frame(height: min(480, max(200, CGFloat(store.visible.count) * 176)))
    }
    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionTitle("АККАУНТЫ")
                    Text("Скрытые аккаунты не опрашиваются. Закреплённые показывают остаток за сессию в строке меню.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    ForEach(store.accounts) { account in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(account.subtitle).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.middle)
                                Text(account.sources.joined(separator: " + ")).font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Toggle("Показывать \(account.subtitle)", isOn: Binding(get: { !store.hidden.contains(account.id) }, set: { store.setVisible(account.id, $0) }))
                                .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                            Button { store.setPinned(account.id, !store.pinned.contains(account.id)) } label: {
                                Image(systemName: store.pinned.contains(account.id) ? "pin.fill" : "pin").foregroundStyle(store.pinned.contains(account.id) ? accent : .secondary)
                            }.buttonStyle(.plain).disabled(store.hidden.contains(account.id)).help("Показывать в строке меню")
                                .accessibilityLabel("Закрепить \(account.subtitle)")
                        }.padding(.vertical, 4)
                    }
                }
                Divider()
                VStack(spacing: 14) {
                    settingToggle("Только значок в строке меню", value: $store.compact)
                    settingToggle("Запускать при входе в macOS", value: Binding(get: { store.loginEnabled }, set: { store.setLogin($0) }))
                    Picker("Обновление", selection: $store.interval) {
                        Text("Каждую минуту").tag(60.0)
                        Text("Раз в 3 минуты").tag(180.0)
                        Text("Раз в 5 минут").tag(300.0)
                        Text("Раз в 10 минут").tag(600.0)
                    }
                }.font(.system(size: 12)).toggleStyle(.switch).controlSize(.small)
                if let error = store.loginError { Text(error).font(.caption).foregroundStyle(.orange) }
                VStack(alignment: .leading, spacing: 6) {
                    Label("Входы остаются на твоём Mac", systemImage: "lock.shield").font(.system(size: 11, weight: .medium))
                    Text("Limits читает существующие входы Codex и OpenCode. Токены отправляются только ChatGPT для получения лимитов. Файлы авторизации не изменяются.")
                        .font(.system(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }.padding(.horizontal, 20).padding(.bottom, 20)
        }.scrollIndicators(.hidden).frame(height: 450)
    }
    private func sectionTitle(_ title: String) -> some View { Text(title).font(.system(size: 9, weight: .semibold)).tracking(1.6).foregroundStyle(.secondary) }
    private func settingToggle(_ title: String, value: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: value).labelsHidden()
        }
    }
}

struct AccountCard: View {
    let account: Account
    let usage: Usage?
    let error: String?
    let pinned: Bool
    let pin: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "terminal").font(.system(size: 15, weight: .medium))
                    .frame(width: 32, height: 32).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(account.title).font(.system(size: 13, weight: .semibold))
                        if let usage { Text(usage.plan.uppercased()).font(.system(size: 8, weight: .semibold)).tracking(0.5).foregroundStyle(.secondary) }
                    }
                    Text(account.subtitle).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
                Button(action: pin) { Image(systemName: pinned ? "pin.fill" : "pin").font(.system(size: 11)).foregroundStyle(pinned ? accent : .secondary).frame(width: 24, height: 28) }
                    .buttonStyle(.plain).help(pinned ? "Убрать из строки меню" : "Закрепить в строке меню").accessibilityLabel(pinned ? "Открепить аккаунт" : "Закрепить аккаунт")
            }
            if let usage {
                VStack(spacing: 12) {
                    ForEach(Array(usage.windows.enumerated()), id: \.offset) { _, window in
                        WindowRow(window: window, stale: error != nil)
                    }
                }.opacity(error == nil ? 1 : 0.45)
            } else if error == nil {
                HStack { Text("Получаем лимиты…").font(.system(size: 11)).foregroundStyle(.secondary); Spacer() }.padding(.vertical, 12)
            }
            if let error {
                Label(error, systemImage: "exclamationmark.circle").font(.system(size: 10)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                if let usage { Text("Последние данные: \(usage.fetchedAt.formatted(date: .omitted, time: .shortened))").font(.system(size: 9)).foregroundStyle(.secondary) }
            }
            Text(account.sources.joined(separator: " + ")).font(.system(size: 9)).foregroundStyle(.tertiary)
        }.padding(14).background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct WindowRow: View {
    let window: UsageWindow
    let stale: Bool
    var tint: Color { window.remaining <= 10 ? .orange : window.remaining <= 25 ? .yellow : accent }
    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.title).font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                if let reset = window.resetsAt {
                    TimelineView(.periodic(from: .now, by: 60)) { _ in
                        Text(resetText(reset)).font(.system(size: 9)).foregroundStyle(.tertiary)
                    }
                }
                Text("\(window.remaining)%").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().frame(minWidth: 35, alignment: .trailing)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.07))
                    Capsule().fill(tint).frame(width: geo.size.width * Double(window.remaining) / 100)
                }
            }.frame(height: 4)
        }.accessibilityElement(children: .ignore)
            .accessibilityLabel("\(window.title): осталось \(window.remaining) процентов\(stale ? ", устаревшие данные" : "")")
    }
}

func relative(_ date: Date) -> String {
    let minutes = Int(Date.now.timeIntervalSince(date) / 60)
    return minutes < 1 ? "только что" : "\(minutes) мин назад"
}
func resetText(_ date: Date) -> String {
    let seconds = max(0, Int(date.timeIntervalSinceNow))
    if seconds == 0 { return "ожидаем сброс" }
    if seconds >= 86400 { return "сброс через \(seconds / 86400) д \(seconds % 86400 / 3600) ч" }
    if seconds >= 3600 { return "сброс через \(seconds / 3600) ч \(seconds % 3600 / 60) м" }
    return "сброс через \(max(1, seconds / 60)) м"
}
