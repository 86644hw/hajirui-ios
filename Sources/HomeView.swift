import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    @State private var selected: ControlDraft?
    @State private var showSettings = false
    @State private var toast: String?

    var body: some View {
        NavigationView {
            List {
                vehicleSection
                controlSections
            }
            .listStyle(.insetGrouped)
            .refreshable {
                _ = await store.loadVehicles()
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
            .sheet(item: $selected) { draft in
                ControlSheet(draft: draft)
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.footnote)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(Capsule())
                        .padding(.bottom, 24)
                        .onTapGesture { self.toast = nil }
                }
            }
        }
        .task {
            if store.vehicles.isEmpty {
                _ = await store.loadVehicles()
            }
        }
    }

    @ViewBuilder
    private var vehicleSection: some View {
        Section("车辆") {
            if store.vehicles.isEmpty {
                HStack {
                    Text(store.busy ? "正在同步车辆…" : "暂无车辆数据，下拉刷新")
                        .foregroundColor(.secondary)
                    Spacer()
                    if store.busy { ProgressView() }
                }
            } else {
                ForEach(store.vehicles) { vehicle in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(vehicle.name).font(.headline)
                        Text(vehicle.vin).font(.caption).foregroundColor(.secondary)
                        if !vehicle.series.isEmpty {
                            Text(vehicle.series).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    @ViewBuilder
    private var controlSections: some View {
        ForEach(store.catalog.tabs) { tab in
            Section(header: Text(tab.title)) {
                let items = store.catalog.items(tab.id)
                if items.isEmpty {
                    Text("该项无可用控制").foregroundColor(.secondary)
                } else {
                    ForEach(items) { item in
                        Button {
                            selected = item
                        } label: {
                            HStack {
                                Text(item.spec.label).foregroundColor(.primary)
                                Spacer()
                                if item.spec.dangerous == true {
                                    Text("高危")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.red.opacity(0.12))
                                        .foregroundColor(.red)
                                        .clipShape(Capsule())
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct ControlSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let draft: ControlDraft

    @State private var values: [String: String] = [:]
    @State private var result: String?

    var body: some View {
        NavigationView {
            Form {
                Section("控制项") {
                    Text(draft.spec.label).font(.headline)
                    Text(draft.spec.path)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                    if let constants = draft.spec.constants, !constants.isEmpty {
                        Text("常量：" + constants.map { "\($0.key)=\($0.value)" }.joined(separator: ", "))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("参数") {
                    let fields = draft.spec.fieldDrafts
                    if fields.isEmpty {
                        Text("无需参数").foregroundColor(.secondary)
                    } else {
                        ForEach(fields) { field in
                            row(field)
                        }
                    }
                }

                Section {
                    Button {
                        run()
                    } label: {
                        HStack {
                            Spacer()
                            if store.busy { ProgressView() } else { Text("执行").fontWeight(.semibold) }
                            Spacer()
                        }
                    }
                    .disabled(store.busy)
                }

                if let result {
                    Section("结果") {
                        Text(result).font(.footnote)
                    }
                }
            }
            .navigationTitle("车控")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear(perform: prime)
        }
    }

    @ViewBuilder
    private func row(_ field: FieldDraft) -> some View {
        if let allowed = field.spec.allowedValues, !allowed.isEmpty {
            Picker(selection: binding(field, fallback: allowed[0]), label: Text(field.name)) {
                ForEach(allowed, id: \.self) { value in
                    Text(value).tag(value)
                }
            }
        } else if field.spec.type == "boolean" || field.spec.type == "bool" {
            Toggle(field.name, isOn: Binding(
                get: { (values[field.name] ?? "0") == "1" },
                set: { values[field.name] = $0 ? "1" : "0" }
            ))
        } else {
            HStack {
                Text(field.name)
                Spacer()
                TextField("值", text: binding(field, fallback: ""))
                    .multilineTextAlignment(.trailing)
                    .keyboardType(keyboard(for: field.spec.type))
            }
        }
    }

    private func keyboard(for type: String) -> UIKeyboardType {
        switch type {
        case "integer", "int", "long", "number", "double", "float":
            return .numbersAndPunctuation
        default:
            return .default
        }
    }

    private func binding(_ field: FieldDraft, fallback: String) -> Binding<String> {
        Binding(
            get: { values[field.name] ?? fallback },
            set: { values[field.name] = $0 }
        )
    }

    private func prime() {
        for field in draft.spec.fieldDrafts where values[field.name] == nil {
            if let allowed = field.spec.allowedValues, let first = allowed.first {
                values[field.name] = first
            } else if field.spec.type == "boolean" {
                values[field.name] = "0"
            } else {
                values[field.name] = ""
            }
        }
    }

    private func run() {
        Task {
            let error = await store.runControl(draft.id, spec: draft.spec, values: values)
            result = error ?? "已下发，原始响应见「设置 → 请求日志」"
        }
    }
}