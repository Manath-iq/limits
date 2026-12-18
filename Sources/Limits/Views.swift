import SwiftUI
import LimitsCore

// Compact native utility: achromatic surfaces, SF typography, white primary action.
enum Palette {
    static let background = adaptive(0x171717, 0xF5F5F5)
    static let surface = adaptive(0x202020, 0xFFFFFF)
    static let raised = adaptive(0x2B2B2B, 0xEAEAEA)
    static let line = adaptive(0x373737, 0xDDDDDD)
    static let text = adaptive(0xEFEFEF, 0x252525)
    static let secondary = adaptive(0xAAAAAA, 0x656565)
    static let accent = text
    static let onAccent = background
    private static func adaptive(_ dark: UInt32, _ light: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
        })
    }
}

private struct Surface: ViewModifier {
    func body(content: Content) -> some View {
        content.background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.line.opacity(0.7), lineWidth: 0.75))
    }
}

private struct QuietButton: ButtonStyle {
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Palette.secondary)
            .background(Palette.raised.opacity(hovered || configuration.isPressed ? 1 : 0), in: RoundedRectangle(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .onHover { hovered = $0 }
    }
}

private struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 12).frame(height: 30)
            .foregroundStyle(Palette.onAccent)
            .background(Palette.accent, in: Capsule())
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
    }
}

struct Panel: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(spacing: 0) {
            header
            if store.settings { settings } else { dashboard }
            Rectangle().fill(Palette.line.opacity(0.6)).frame(height: 0.5)
            footer
        }
        .frame(width: 400)
        .foregroundStyle(Palette.text)
        .background(Palette.background)
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.settings ? "Настройки" : "Limits")
                    .font(.system(size: 24, weight: .bold)).tracking(-0.7)
                Text(store.settings ? "Подстрой под себя" : "Твой запас на сегодня")
                    .font(.system(size: 11)).foregroundStyle(Palette.secondary)
            }
            Spacer(minLength: 4)
            if store.settings {
                Button { store.settings = false } label: { Label("Готово", systemImage: "checkmark") }
                    .buttonStyle(PrimaryButton())
            } else {
                Button { store.refresh() } label: {
                    Label(store.refreshing ? "Обновляем" : "Обновить", systemImage: "arrow.clockwise")
                }.buttonStyle(PrimaryButton()).disabled(store.refreshing).focusEffectDisabled()
                Button { store.settings = true } label: {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 14, weight: .medium)).frame(width: 28, height: 30)
                }.buttonStyle(QuietButton()).help("Настройки").accessibilityLabel("Настройки")
            }
        }.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 18)
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.visible.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.bar.xaxis").font(.system(size: 30, weight: .light)).foregroundStyle(Palette.secondary)
                        Text(store.accounts.isEmpty ? "Подключения не найдены" : "Всё скрыто").font(.headline)
                        Text(store.accounts.isEmpty ? "Войди в Codex или OpenCode на этом Mac, затем обнови подключения." : "Включи нужные аккаунты в настройках.")
                            .font(.system(size: 12)).foregroundStyle(Palette.secondary).multilineTextAlignment(.center)
                        Button("Настройки") { store.settings = true }.buttonStyle(PrimaryButton())
                    }.frame(maxWidth: .infinity).padding(.vertical, 30)
                } else {
                    overview
                    VStack(spacing: 10) {
                        HStack {
                            Text("Аккаунты").font(.system(size: 12, weight: .semibold))
                            Spacer()
                            Text("\(store.visible.count) показано").font(.system(size: 10)).foregroundStyle(Palette.secondary)
                        }.padding(.horizontal, 4)
                        VStack(spacing: 0) {
                            ForEach(Array(store.visible.enumerated()), id: \.element.id) { index, account in
                                if index > 0 { Rectangle().fill(Palette.line.opacity(0.65)).frame(height: 0.5).padding(.horizontal, 16) }
                                AccountCard(account: account, usage: store.usage[account.id], error: store.errors[account.id], pinned: store.pinned.contains(account.id)) {
                                    store.setPinned(account.id, !store.pinned.contains(account.id))
                                }
                            }
                        }.modifier(Surface())
                    }
                }
                ForEach(store.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.circle").font(.caption).foregroundStyle(Palette.secondary) }
            }.padding(.horizontal, 16).padding(.bottom, 16)
        }.scrollIndicators(.never)
            .frame(height: min(440, max(220, CGFloat(store.visible.count) * 145 + 190)))
    }

    private var overview: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let summary = store.overview(at: context.date)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Общий остаток", systemImage: "square.grid.2x2")
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text("\(summary.accounts) из \(store.visible.count)")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.secondary)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Palette.raised, in: Capsule())
                        .accessibilityLabel("Данные по \(summary.accounts) из \(store.visible.count) аккаунтов")
                }
                if summary.rows.isEmpty {
                    Text(store.refreshing ? "Получаем лимиты…" : "Нет свежих данных")
                        .font(.system(size: 13)).foregroundStyle(Palette.secondary).padding(.vertical, 12)
                } else {
                    HStack(alignment: .top, spacing: 20) {
                        ForEach(Array(summary.rows.prefix(2)), id: \.window.id) { row in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(row.window.title).font(.system(size: 11)).foregroundStyle(Palette.secondary)
                                HStack(alignment: .firstTextBaseline, spacing: 1) {
                                    Text("\(row.window.remaining)").font(.system(size: 38, weight: .semibold)).tracking(-1.5)
                                    Text("%").font(.system(size: 20, weight: .medium)).foregroundStyle(Palette.secondary)
                                }.monospacedDigit()
                                LimitBar(remaining: row.window.remaining).frame(height: 4)
                                Text("\(row.count) акк.").font(.system(size: 9)).foregroundStyle(Palette.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    ForEach(Array(summary.rows.dropFirst(2)), id: \.window.id) { row in
                        WindowRow(window: UsageWindow(title: "\(row.window.title) · \(row.count) акк.", used: row.window.used, resetsAt: nil), stale: false)
                    }
                }
                Text("Среднее по аккаунтам · объём зависит от тарифа")
                    .font(.system(size: 9)).foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(16).modifier(Surface())
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            if store.refreshing {
                ProgressView().controlSize(.mini).scaleEffect(0.75).frame(width: 10, height: 10)
            } else {
                if store.errors.isEmpty {
                    Circle().fill(Palette.secondary).frame(width: 5, height: 5)
                } else {
                    Image(systemName: "exclamationmark.circle").font(.system(size: 10)).foregroundStyle(Palette.secondary)
                        .accessibilityLabel("Есть ошибки обновления")
                }
            }
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text(store.refreshing ? "Обновляем лимиты…" : store.lastUpdated.map { "Обновлено \(relative($0))" } ?? "Локальные подключения")
                    .font(.system(size: 10)).foregroundStyle(Palette.secondary)
            }
            Spacer()
            Menu {
                Button("Обновить подключения") { store.refresh() }
                Divider()
                Button("Завершить Limits") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            } label: { Image(systemName: "ellipsis").frame(width: 24, height: 24) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Действия").accessibilityLabel("Действия")
        }.padding(.horizontal, 20).padding(.vertical, 8)
    }

    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionTitle("Аккаунты")
                    VStack(spacing: 0) {
                        ForEach(Array(store.accounts.enumerated()), id: \.element.id) { index, account in
                            if index > 0 { Divider().overlay(Palette.line).padding(.horizontal, 14) }
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(account.subtitle).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.middle)
                                    Text(account.sources.joined(separator: " + ")).font(.system(size: 10)).foregroundStyle(Palette.secondary)
                                }
                                Spacer(minLength: 4)
                                Toggle("Показывать \(account.subtitle)", isOn: Binding(get: { !store.hidden.contains(account.id) }, set: { store.setVisible(account.id, $0) }))
                                    .labelsHidden().toggleStyle(.switch).controlSize(.mini).tint(Palette.accent)
                                Button { store.setPinned(account.id, !store.pinned.contains(account.id)) } label: {
                                    Image(systemName: store.pinned.contains(account.id) ? "pin.fill" : "pin")
                                        .frame(width: 24, height: 28)
                                }.buttonStyle(QuietButton()).disabled(store.hidden.contains(account.id))
                                    .help("Показывать в строке меню").accessibilityLabel("Закрепить \(account.subtitle)")
                            }.padding(14)
                        }
                        if store.accounts.isEmpty { Text("Пока нет подключений").font(.system(size: 12)).foregroundStyle(Palette.secondary).padding(16) }
                    }.modifier(Surface())
                    Text("Скрытые аккаунты не опрашиваются. Булавка выводит остаток в строку меню.")
                        .font(.system(size: 10)).foregroundStyle(Palette.secondary).padding(.horizontal, 4)
                }
                VStack(alignment: .leading, spacing: 10) {
                    sectionTitle("Приложение")
                    VStack(spacing: 16) {
                        settingToggle("Только значок в строке меню", value: $store.compact)
                        settingToggle("Запускать при входе", value: Binding(get: { store.loginEnabled }, set: { store.setLogin($0) }))
                        Picker("Обновление", selection: $store.interval) {
                            Text("Каждую минуту").tag(60.0)
                            Text("Раз в 3 минуты").tag(180.0)
                            Text("Раз в 5 минут").tag(300.0)
                            Text("Раз в 10 минут").tag(600.0)
                        }
                    }.font(.system(size: 11)).toggleStyle(.switch).controlSize(.small).tint(Palette.accent)
                        .padding(16).modifier(Surface())
                }
                if let error = store.loginError { Label(error, systemImage: "exclamationmark.circle").font(.caption).foregroundStyle(Palette.secondary) }
                VStack(alignment: .leading, spacing: 6) {
                    Label("Входы остаются на твоём Mac", systemImage: "lock.shield").font(.system(size: 11, weight: .medium))
                    Text("Токены отправляются только ChatGPT для получения лимитов. Файлы авторизации не изменяются.")
                        .font(.system(size: 10)).foregroundStyle(Palette.secondary).fixedSize(horizontal: false, vertical: true)
                }.padding(.horizontal, 4)
            }.padding(.horizontal, 16).padding(.bottom, 20)
        }.scrollIndicators(.never).frame(height: 440)
    }
    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.system(size: 12, weight: .semibold)).padding(.horizontal, 4)
    }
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "terminal").font(.system(size: 14, weight: .medium))
                    .frame(width: 32, height: 32)
                    .background(LinearGradient(colors: [Palette.raised, Palette.background], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.line, lineWidth: 0.75))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(account.title).font(.system(size: 12, weight: .semibold))
                        if let usage {
                            Text(usage.plan.capitalized).font(.system(size: 9, weight: .medium)).foregroundStyle(Palette.secondary)
                                .padding(.horizontal, 5).padding(.vertical, 2).background(Palette.raised, in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    Text(account.subtitle).font(.system(size: 10)).foregroundStyle(Palette.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
                Button(action: pin) {
                    Image(systemName: pinned ? "pin.fill" : "pin").font(.system(size: 11))
                        .foregroundStyle(pinned ? Palette.text : Palette.secondary).frame(width: 26, height: 28)
                }.buttonStyle(QuietButton()).help(pinned ? "Убрать из строки меню" : "Закрепить в строке меню")
                    .accessibilityLabel(pinned ? "Открепить аккаунт" : "Закрепить аккаунт")
            }
            if let usage {
                VStack(spacing: 10) {
                    ForEach(Array(usage.windows.enumerated()), id: \.offset) { _, window in
                        WindowRow(window: window, stale: error != nil)
                    }
                }.opacity(error == nil ? 1 : 0.45)
            } else if error == nil {
                Text("Получаем лимиты…").font(.system(size: 11)).foregroundStyle(Palette.secondary).padding(.vertical, 6)
            }
            if let error {
                Label(error, systemImage: "exclamationmark.circle").font(.system(size: 10)).foregroundStyle(Palette.secondary).fixedSize(horizontal: false, vertical: true)
                if let usage { Text("Последние данные: \(usage.fetchedAt.formatted(date: .omitted, time: .shortened))").font(.system(size: 9)).foregroundStyle(Palette.secondary) }
            }
            Text(account.sources.joined(separator: " + ")).font(.system(size: 9)).foregroundStyle(Palette.secondary)
        }.padding(16)
    }
}

struct LimitBar: View {
    let remaining: Int
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.line)
                Capsule().fill(Palette.accent)
                    .frame(width: geo.size.width * Double(remaining) / 100)
            }
        }.accessibilityHidden(true)
    }
}

struct WindowRow: View {
    let window: UsageWindow
    let stale: Bool
    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(window.title).font(.system(size: 10)).foregroundStyle(Palette.secondary)
                Spacer(minLength: 4)
                if let reset = window.resetsAt {
                    TimelineView(.periodic(from: .now, by: 60)) { _ in
                        Text(resetText(reset)).font(.system(size: 9)).foregroundStyle(Palette.secondary)
                    }
                }
                Text("\(window.remaining)%").font(.system(size: 12, weight: .semibold)).monospacedDigit().frame(minWidth: 30, alignment: .trailing)
            }
            LimitBar(remaining: window.remaining).frame(height: 3)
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
