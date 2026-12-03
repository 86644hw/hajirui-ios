import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var store: AppStore

    @State private var mode: LoginMode = .sms
    @State private var phone: String = ""
    @State private var password: String = ""
    @State private var code: String = ""
    @State private var tip: String?
    @State private var showSettings = false

    enum LoginMode: String, CaseIterable, Identifiable {
        case sms = "短信"
        case password = "密码"

        var id: String { rawValue }
    }

    private var canSubmit: Bool {
        if phone.count < 6 { return false }
        return mode == .password ? !password.isEmpty : code.count >= 4
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Picker("登录方式", selection: $mode) {
                        ForEach(LoginMode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("账号") {
                    TextField("手机号", text: $phone)
                        .keyboardType(.numberPad)
                        .textContentType(.telephoneNumber)

                    if mode == .password {
                        SecureField("登录密码", text: $password)
                    } else {
                        HStack {
                            TextField("短信验证码", text: $code)
                                .keyboardType(.numberPad)
                            Button("获取") {
                                Task {
                                    let error = await store.sendSMS(phone: phone)
                                    tip = error ?? "验证码已发送"
                                }
                            }
                            .disabled(store.busy || phone.count < 6)
                        }
                    }
                }

                Section {
                    Button {
                        submit()
                    } label: {
                        HStack {
                            Spacer()
                            if store.busy {
                                ProgressView()
                            } else {
                                Text("登录").fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(store.busy || !canSubmit)
                }

                if let tip {
                    Section {
                        Text(tip).font(.footnote).foregroundColor(.secondary)
                    }
                }

                Section {
                    Text("接口地址与请求头在「设置」里可改；登录、车辆列表、车控共用同一份配置。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("哈基瑞")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                NavigationView {
                    SettingsView()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("关闭") { showSettings = false }
                            }
                        }
                }
            }
        }
    }

    private func submit() {
        Task {
            let error: String?
            if mode == .password {
                error = await store.loginWithPassword(phone: phone, password: password)
            } else {
                error = await store.loginWithSMS(phone: phone, code: code)
            }
            if let error = error {
                tip = error
            } else {
                tip = "登录成功"
                _ = await store.loadVehicles()
            }
        }
    }
}

