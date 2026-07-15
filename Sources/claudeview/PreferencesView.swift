import SwiftUI

struct PreferencesView: View {
    @EnvironmentObject private var prefs: AppPreferences
    @State private var newHost: String = ""

    var body: some View {
        Form {
            Section("Exibição") {
                Toggle("Mostrar porcentagem na barra de menu", isOn: $prefs.showPercentage)
                HStack {
                    Text("Limite de alerta")
                    Slider(value: $prefs.alertThreshold, in: 50...99, step: 1)
                    Text("\(Int(prefs.alertThreshold))%").monospacedDigit()
                }
            }

            Section("Histórico") {
                Stepper("Janela de estatísticas: \(prefs.historyWindowDays) dia(s)",
                        value: $prefs.historyWindowDays, in: 1...30)
                Stepper("Intervalo de atualização: \(prefs.refreshInterval)s",
                        value: $prefs.refreshInterval, in: 15...600, step: 15)
            }

            Section("Máquinas remotas (via SSH)") {
                Text("Alias do ~/.ssh/config de cada máquina onde você roda o Claude Code remotamente (ex: sua VM/servidor).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(prefs.remoteHosts, id: \.self) { host in
                    HStack {
                        Text(host)
                        Spacer()
                        Button(role: .destructive) {
                            prefs.remoteHosts.removeAll { $0 == host }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack {
                    TextField("ex: pop", text: $newHost)
                        .onSubmit(addHost)
                    Button("Adicionar", action: addHost)
                        .disabled(newHost.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .padding(16)
        .frame(width: 380, height: 300)
    }

    private func addHost() {
        let trimmed = newHost.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !prefs.remoteHosts.contains(trimmed) else { return }
        prefs.remoteHosts.append(trimmed)
        newHost = ""
    }
}
