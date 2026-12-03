import Foundation

// MARK: - 车控清单（由 APK 内 assets/control_catalog.json 原样沿用）

struct FieldSpec: Codable, Hashable {
    var type: String = "string"
    var required: Bool?
    var allowedValues: [String]?

    init() {}

    enum CodingKeys: String, CodingKey { case type, required, allowedValues }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "string"
        required = try c.decodeIfPresent(Bool.self, forKey: .required)
        allowedValues = try c.decodeIfPresent([String].self, forKey: .allowedValues)
    }
}

struct ControlSpec: Codable, Hashable {
    var label: String
    var category: String
    var path: String
    var dangerous: Bool?
    var permissionIds: [String]?
    var constants: [String: String]?
    var fields: [String: FieldSpec]?
    var liveVerified: Bool?

    var fieldDrafts: [FieldDraft] {
        let map = fields ?? [:]
        return map.keys.sorted().map { name in
            FieldDraft(name: name, spec: map[name] ?? FieldSpec())
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? "未命名"
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "assist"
        path = try c.decodeIfPresent(String.self, forKey: .path) ?? ""
        dangerous = try c.decodeIfPresent(Bool.self, forKey: .dangerous)
        permissionIds = try c.decodeIfPresent([String].self, forKey: .permissionIds)
        constants = try c.decodeIfPresent([String: String].self, forKey: .constants)
        fields = try c.decodeIfPresent([String: FieldSpec].self, forKey: .fields)
        liveVerified = try c.decodeIfPresent(Bool.self, forKey: .liveVerified)
    }

    enum CodingKeys: String, CodingKey {
        case label, category, path, dangerous, permissionIds, constants, fields, liveVerified
    }
}

struct FieldDraft: Identifiable {
    var name: String
    var spec: FieldSpec
    var id: String { name }
}

struct ControlDraft: Identifiable {
    var id: String
    var spec: ControlSpec
}

struct CategoryTab: Identifiable {
    var id: String
    var title: String
}

struct Catalog: Codable {
    var version: Int
    var platform: Int?
    var controls: [String: ControlSpec]

    static let empty = Catalog(version: 0, platform: nil, controls: [:])

    static func load() -> Catalog {
        guard let url = Bundle.main.url(forResource: "control_catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Catalog.self, from: data) else {
            return .empty
        }
        return decoded
    }

    static let titles: [String: String] = [
        "energy": "能量",
        "body": "车身",
        "cabin": "座舱",
        "assist": "辅助"
    ]

    var tabs: [CategoryTab] {
        let present = Set(controls.values.map { $0.category })
        let known = ["energy", "body", "cabin", "assist"].filter { present.contains($0) }
        let rest = present.subtracting(known).sorted()
        return (known + rest).map { CategoryTab(id: $0, title: Catalog.titles[$0] ?? $0) }
    }

    func items(_ category: String) -> [ControlDraft] {
        controls
            .filter { $0.value.category == category }
            .map { ControlDraft(id: $0.key, spec: $0.value) }
            .sorted { $0.spec.label < $1.spec.label }
    }
}

// MARK: - 会话

struct Session: Codable {
    var phone: String = ""
    var userId: String = ""
    var accessToken: String = ""
    var refreshToken: String = ""
    var sdkToken: String = ""
    var tspToken: String = ""
    var updatedAt: Date = Date()

    var isSignedIn: Bool { !accessToken.isEmpty || !sdkToken.isEmpty }
}

struct Vehicle: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var vin: String
    var series: String
    var detail: String
}

// MARK: - 接口配置（设置页可整体改写）

struct APIProfile: Codable {
    var uaaBase: String = "https://uaa2c.chery.cn"
    var lionBase: String = "https://app-lioncloud.mychery.com"
    var consumerBase: String = "https://mobile-consumer-sapp.chery.cn"
    var driveBase: String = "https://cloudrivechery.mychery.com"

    var smsPath: String = "/api/v1/common/mobile/sms"
    var smsLoginPath: String = "/api/v1/uaa/mobile/mobile-code-login"
    var passwordLoginPath: String = "/iapp/user/loginWithBody2"
    var refreshPath: String = "/api/v1/uaa/oauth/refresh-token"
    var secretPath: String = "/api/v1/common/secret"
    var appSecretPath: String = "/api/v1/uaa/mobile/token/secret/app"
    var vehicleListPath: String = "/iapp/appUserCar/v2/myCarList"

    var commonHeaders: [String: String] = [
        "User-Agent": "Hajirui/1.0 (personal car app; +https://hajirui-api.dalao.me)",
        "Accept": "application/json",
        "Content-Type": "application/json",
        "clientType": "APP",
        "channelCode": "cheryApp",
        "appId": "cheryApp"
    ]

    var controlHeaders: [String: String] = [
        "sdkToken": "${sdkToken}",
        "userId": "${userId}",
        "Accept": "application/json",
        "Content-Type": "application/json"
    ]

    var extraSmsParams: [String: String] = ["smsType": "1"]
    var extraSmsLoginParams: [String: String] = ["loginType": "SMS"]
    var extraPasswordParams: [String: String] = ["loginType": "PASSWORD"]

    init() {}

    enum CodingKeys: String, CodingKey {
        case uaaBase, lionBase, consumerBase, driveBase
        case smsPath, smsLoginPath, passwordLoginPath, refreshPath
        case secretPath, appSecretPath, vehicleListPath
        case commonHeaders, controlHeaders
        case extraSmsParams, extraSmsLoginParams, extraPasswordParams
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = APIProfile()
        uaaBase = try c.decodeIfPresent(String.self, forKey: .uaaBase) ?? base.uaaBase
        lionBase = try c.decodeIfPresent(String.self, forKey: .lionBase) ?? base.lionBase
        consumerBase = try c.decodeIfPresent(String.self, forKey: .consumerBase) ?? base.consumerBase
        driveBase = try c.decodeIfPresent(String.self, forKey: .driveBase) ?? base.driveBase
        smsPath = try c.decodeIfPresent(String.self, forKey: .smsPath) ?? base.smsPath
        smsLoginPath = try c.decodeIfPresent(String.self, forKey: .smsLoginPath) ?? base.smsLoginPath
        passwordLoginPath = try c.decodeIfPresent(String.self, forKey: .passwordLoginPath) ?? base.passwordLoginPath
        refreshPath = try c.decodeIfPresent(String.self, forKey: .refreshPath) ?? base.refreshPath
        secretPath = try c.decodeIfPresent(String.self, forKey: .secretPath) ?? base.secretPath
        appSecretPath = try c.decodeIfPresent(String.self, forKey: .appSecretPath) ?? base.appSecretPath
        vehicleListPath = try c.decodeIfPresent(String.self, forKey: .vehicleListPath) ?? base.vehicleListPath
        commonHeaders = try c.decodeIfPresent([String: String].self, forKey: .commonHeaders) ?? base.commonHeaders
        controlHeaders = try c.decodeIfPresent([String: String].self, forKey: .controlHeaders) ?? base.controlHeaders
        extraSmsParams = try c.decodeIfPresent([String: String].self, forKey: .extraSmsParams) ?? base.extraSmsParams
        extraSmsLoginParams = try c.decodeIfPresent([String: String].self, forKey: .extraSmsLoginParams) ?? base.extraSmsLoginParams
        extraPasswordParams = try c.decodeIfPresent([String: String].self, forKey: .extraPasswordParams) ?? base.extraPasswordParams
    }
}

// MARK: - 日志

struct LogLine: Identifiable {
    var id = UUID()
    var time = Date()
    var title: String
    var detail: String
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}