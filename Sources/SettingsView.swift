import SwiftUI

struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundColor(.secondary)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var draft: String = ""
    @State private var message: String?
    @State private var showLog = false

    var body: some View {
        Form {
            Section("账号") {
                InfoRow(title: "手机号", value: store.session.phone.isEmpty ? "未登录" : store.session.phone)
                InfoRow(title: "accessToken", value: store.session.accessToken.isEmpty ? "无" : "已获取")
                InfoRow(title: "sdkToken", value: store.session.sdkToken.isEmpty ? "无" : "已获取")
                InfoRow(title: "车辆数", value: "\(store.vehicles.count)")
                Button("刷新 accessToken / sdkToken") {
                    Task {
                        let error = await store.refreshAppSecret()
                        message = error ?? "已刷新"
                    }
                }
                Button("退出登录", role: .destructive) {
                    store.signOut()
                }
            }

            Section("接口配置") {
                TextEditor(text: $draft)
                    .font(.system(.footnote, design: .monospaced))
                    .frame(minHeight: 260)
                HStack {
                    Button("保存") {
                        message = store.saveProfileJSON(draft)
                    }
                    Spacer()
                    Button("从当前重置") {
                        draft = store.profileJSON()
                        message = nil
                    }
                }
                if let message {
                    Text(message).font(.footnote).foregroundColor(.secondary)
                }
                Text("占位符可用：${accessToken} ${refreshToken} ${sdkToken} ${userId} ${phone}")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Section("外观") {
                Picker("主题", selection: Binding(
                    get: { store.appearance },
                    set: { store.appearance = $0; store.saveAppearance() }
                )) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("诊断") {
                Button("请求日志（\(store.logs.count)）") { showLog = true }
                Button("重新拉取车辆列表") {
                    Task {
                        let error = await store.loadVehicles()
                        message = error ?? "已更新 \(store.vehicles.count) 辆"
                    }
                }
            }

            Section("关于") {
                InfoRow(title: "应用", value: "哈基瑞 iOS 1.0.8")
                InfoRow(title: "车控条目", value: "\(store.catalog.controls.count)")
                InfoRow(title: "清单版本", value: "\(store.catalog.version)")
            }
        }
        .navigationTitle("设置")
        .onAppear {
            if draft.isEmpty { draft = store.profileJSON() }
        }
        .sheet(isPresented: $showLog) {
            NavigationView {
                LogView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { showLog = false }
                        }
                    }
            }
        }
    }
}

struct LogView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            if store.logs.isEmpty {
                Text("暂无请求").foregroundColor(.secondary)
            } else {
                ForEach(store.logs) { line in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(line.title).font(.subheadline).fontWeight(.semibold)
                            Spacer()
                            Text(line.time, style: .time)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Text(line.detail)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("请求日志")
    }
}