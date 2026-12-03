import Foundation
import SwiftUI

final class AppStore: ObservableObject {
    @Published var session: Session
    @Published var profile: APIProfile
    @Published var vehicles: [Vehicle] = []
    @Published var logs: [LogLine] = []
    @Published var busy: Bool = false
    @Published var appearance: AppearanceMode = .system

    let catalog = Catalog.load()

    init() {
        session = Store.load(Session.self, name: "session.json") ?? Session()
        profile = Store.load(APIProfile.self, name: "profile.json") ?? APIProfile()
        appearance = Store.load(AppearanceMode.self, name: "appearance.json") ?? .system
    }

    // MARK: - 基础

    @MainActor
    func log(_ title: String, _ detail: String) {
        logs.insert(LogLine(title: title, detail: detail), at: 0)
        if logs.count > 300 {
            logs.removeLast(logs.count - 300)
        }
    }

    @MainActor
    func persistSession() {
        Store.save(session, name: "session.json")
    }

    @MainActor
    func saveAppearance() {
        Store.save(appearance, name: "appearance.json")
    }

    @MainActor
    func signOut() {
        session = Session()
        vehicles = []
        Store.remove("session.json")
        log("退出登录", "本地会话已清除")
    }

    private func expand(_ template: String) -> String {
        var text = template
        text = text.replacingOccurrences(of: "${sdkToken}", with: session.sdkToken)
        text = text.replacingOccurrences(of: "${accessToken}", with: session.accessToken)
        text = text.replacingOccurrences(of: "${refreshToken}", with: session.refreshToken)
        text = text.replacingOccurrences(of: "${userId}", with: session.userId)
        text = text.replacingOccurrences(of: "${phone}", with: session.phone)
        return text
    }

    private func headers(_ extra: [String: String]) -> [String: String] {
        var merged = profile.commonHeaders
        for (key, value) in extra {
            merged[key] = expand(value)
        }
        return merged
    }

    private func adopt(_ json: Any?, phone: String) {
        let root: Any = json ?? [:]
        if session.phone.isEmpty { session.phone = phone }
        if let value = JSONProbe.string(JSONProbe.findValue(in: root, keys: ["access_token", "accessToken"])) {
            session.accessToken = value
        }
        if let value = JSONProbe.string(JSONProbe.findValue(in: root, keys: ["refresh_token", "refreshToken"])) {
            session.refreshToken = value
        }
        if let value = JSONProbe.string(JSONProbe.findValue(in: root, keys: ["sdk_token", "sdkToken"])) {
            session.sdkToken = value
        }
        if let value = JSONProbe.string(JSONProbe.findValue(in: root, keys: ["tsp_token", "tspToken"])) {
            session.tspToken = value
        }
        if let value = JSONProbe.string(JSONProbe.findValue(in: root, keys: ["userId", "user_id"])) {
            session.userId = value
        }
        session.updatedAt = Date()
        Store.save(session, name: "session.json")
    }

    // MARK: - 登录

    @MainActor
    func sendSMS(phone: String) async -> String? {
        busy = true
        defer { busy = false }
        var body: [String: Any] = ["phone": phone]
        for (key, value) in profile.extraSmsParams { body[key] = value }
        let spec = RequestSpec(base: profile.uaaBase, path: profile.smsPath, headers: headers([:]), json: body)
        do {
            let result = try await HttpClient.send(spec)
            log("发送验证码", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            return result.status < 400 ? nil : "发送失败 HTTP \(result.status)"
        } catch {
            log("发送验证码失败", error.localizedDescription)
            return error.localizedDescription
        }
    }

    @MainActor
    func loginWithSMS(phone: String, code: String) async -> String? {
        busy = true
        defer { busy = false }
        var body: [String: Any] = [
            "phone": phone,
            "loginName": phone,
            "smsOTPCode": code
        ]
        for (key, value) in profile.extraSmsLoginParams { body[key] = value }
        let spec = RequestSpec(base: profile.uaaBase, path: profile.smsLoginPath, headers: headers([:]), json: body)
        do {
            let result = try await HttpClient.send(spec)
            log("短信登录", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            guard result.status < 400 else { return "登录失败 HTTP \(result.status)" }
            adopt(result.json, phone: phone)
            guard session.isSignedIn else { return "登录返回里没找到 token，检查设置里的接口配置" }
            _ = await refreshAppSecret()
            return nil
        } catch {
            log("短信登录失败", error.localizedDescription)
            return error.localizedDescription
        }
    }

    @MainActor
    func loginWithPassword(phone: String, password: String) async -> String? {
        busy = true
        defer { busy = false }
        var body: [String: Any] = [
            "loginName": phone,
            "phone": phone,
            "password": password
        ]
        for (key, value) in profile.extraPasswordParams { body[key] = value }
        let spec = RequestSpec(base: profile.consumerBase, path: profile.passwordLoginPath, headers: headers([:]), json: body)
        do {
            let result = try await HttpClient.send(spec)
            log("密码登录", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            guard result.status < 400 else { return "登录失败 HTTP \(result.status)" }
            adopt(result.json, phone: phone)
            guard session.isSignedIn else { return "登录返回里没找到 token，检查设置里的接口配置" }
            _ = await refreshAppSecret()
            return nil
        } catch {
            log("密码登录失败", error.localizedDescription)
            return error.localizedDescription
        }
    }

    @MainActor
    func refreshToken() async -> String? {
        guard !session.refreshToken.isEmpty else { return "没有 refreshToken" }
        let body: [String: Any] = [
            "grant_type": "refresh_token",
            "refresh_token": session.refreshToken
        ]
        let spec = RequestSpec(base: profile.uaaBase, path: profile.refreshPath, headers: headers([:]), json: body)
        do {
            let result = try await HttpClient.send(spec)
            log("刷新 token", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            guard result.status < 400 else { return "刷新失败 HTTP \(result.status)" }
            adopt(result.json, phone: session.phone)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    @MainActor
    func refreshAppSecret() async -> String? {
        guard !session.accessToken.isEmpty else { return "缺少 accessToken" }
        let auth = ["Authorization": session.accessToken, "access_token": session.accessToken]
        do {
            let result = try await HttpClient.send(
                RequestSpec(base: profile.uaaBase, path: profile.appSecretPath, headers: headers(auth), json: [:])
            )
            log("换取 sdkToken", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            if result.status < 400 {
                adopt(result.json, phone: session.phone)
            }
            return result.status < 400 ? nil : "HTTP \(result.status)"
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: - 车辆

    @MainActor
    func loadVehicles() async -> String? {
        busy = true
        defer { busy = false }
        if session.accessToken.isEmpty {
            _ = await refreshToken()
        }
        let auth = [
            "Authorization": "${accessToken}",
            "access_token": "${accessToken}",
            "sdkToken": "${sdkToken}"
        ]
        let spec = RequestSpec(
            base: profile.consumerBase,
            path: profile.vehicleListPath,
            method: "GET",
            headers: headers(auth)
        )
        do {
            let result = try await HttpClient.send(spec)
            log("车辆列表", "HTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            guard result.status < 400 else { return "HTTP \(result.status)" }
            vehicles = AppStore.parseVehicles(result.json)
            return vehicles.isEmpty ? "返回里没解析到车辆" : nil
        } catch {
            log("车辆列表失败", error.localizedDescription)
            return error.localizedDescription
        }
    }

    static func parseVehicles(_ json: Any?) -> [Vehicle] {
        var found: [Vehicle] = []

        func walk(_ any: Any, depth: Int) {
            guard depth < 10 else { return }
            if let dict = any as? [String: Any] {
                let vin = JSONProbe.string(dict["vin"]) ?? JSONProbe.string(dict["VIN"])
                if let vin = vin, !vin.isEmpty {
                    let name = JSONProbe.string(dict["nickName"])
                        ?? JSONProbe.string(dict["vehicleName"])
                        ?? JSONProbe.string(dict["carName"])
                        ?? vin
                    let id = JSONProbe.string(dict["vehicleId"])
                        ?? JSONProbe.string(dict["id"])
                        ?? vin
                    let series = JSONProbe.string(dict["seriesName"])
                        ?? JSONProbe.string(dict["modelName"])
                        ?? ""
                    found.append(Vehicle(id: id, name: name, vin: vin, series: series, detail: JSONProbe.pretty(dict)))
                }
                for (_, value) in dict { walk(value, depth: depth + 1) }
            } else if let array = any as? [Any] {
                for item in array { walk(item, depth: depth + 1) }
            }
        }

        walk(json ?? [:], depth: 0)
        var seen = Set<String>()
        return found.filter { seen.insert($0.vin).inserted }
    }

    // MARK: - 车控下发

    @MainActor
    func runControl(_ id: String, spec: ControlSpec, values: [String: String]) async -> String? {
        busy = true
        defer { busy = false }

        var body: [String: Any] = spec.constants ?? [:]
        for (name, text) in values {
            let fieldSpec = spec.fields?[name]
            if let allowed = fieldSpec?.allowedValues, !allowed.isEmpty {
                body[name] = text
            } else if let type = fieldSpec?.type, text.isEmpty == false {
                body[name] = AppStore.cast(text, type: type)
            } else if !text.isEmpty {
                body[name] = text
            }
        }

        let request = RequestSpec(
            base: profile.lionBase,
            path: spec.path,
            headers: headers(profile.controlHeaders),
            json: body
        )
        do {
            let result = try await HttpClient.send(request)
            log(spec.label, "POST \(spec.path)\n\(JSONProbe.pretty(body))\nHTTP \(result.status)\n\(JSONProbe.pretty(result.json))")
            guard result.status < 400 else { return "HTTP \(result.status)" }
            if let message = JSONProbe.string(JSONProbe.findValue(in: result.json ?? [:], keys: ["message", "msg", "errorMsg", "errMsg"])) {
                return message
            }
            return nil
        } catch {
            log("\(spec.label) 失败", error.localizedDescription)
            return error.localizedDescription
        }
    }

    static func cast(_ text: String, type: String) -> Any {
        switch type {
        case "integer", "int", "long":
            return Int(text) ?? 0
        case "number", "double", "float", "decimal":
            return Double(text) ?? 0
        case "boolean", "bool":
            let lower = text.lowercased()
            return lower == "1" || lower == "true" || lower == "yes" || lower == "on"
        default:
            return text
        }
    }

    // MARK: - 配置编辑

    @MainActor
    func profileJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(profile),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    @MainActor
    func saveProfileJSON(_ text: String) -> String? {
        guard let data = text.data(using: .utf8) else { return "文本编码失败" }
        guard let decoded = try? JSONDecoder().decode(APIProfile.self, from: data) else {
            return "JSON 解析失败，点「从当前重置」拿回完整结构再改"
        }
        profile = decoded
        Store.save(profile, name: "profile.json")
        return "已保存"
    }
}