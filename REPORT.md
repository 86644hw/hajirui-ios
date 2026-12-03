# 哈基瑞 1.0.8 · APK 拆解与 iOS 移植对照

## 1. 包体事实

| 项 | 值 |
| --- | --- |
| 文件 | 哈基瑞_1.0.8.apk（3,612,437 字节） |
| 包名 | `com.inkedus.hajirui` |
| 构建 | Kotlin 2.4.21 / Gradle 8.14.3 / Java 17 target |
| UI | Jetpack Compose（material、material-ripple、activity-compose、lifecycle-viewmodel-compose） |
| 网络 | okhttp3（dex 内含 okhttp3 资源目录） |
| 原生 so | 仅 `libandroidx.graphics.path.so`（4 个 ABI），**没有** Flutter / Unity / RN 引擎 |
| dex | 单 `classes.dex` 4,188,060 字节，资源名被混淆（res/Ld.png、res/iO.png…） |
| 资产 | `assets/control_catalog.json`（15,195 字节，车控清单）、`assets/dexopt/baseline.prof*` |
| 图标 | `res/ko.png` 等 4 张 432×432 RGBA |

结论：这是一个 Kotlin + Compose 的原生客户端，业务逻辑全在 DEX 里，**不存在可复用字节码到 iOS 的迁移路径**，只能在 iOS 侧重写界面与网络层。

## 2. 逆向到的服务端面

从 DEX 字符串池取出的真实调用地址与路径（未做臆测补充）：

| 用途 | 地址 |
| --- | --- |
| UAA 主域 | `https://uaa2c.chery.cn` |
| 发短信 | `/api/v1/common/mobile/sms` |
| 短信登录 | `/api/v1/uaa/mobile/mobile-code-login` |
| 刷新令牌 | `/api/v1/uaa/oauth/refresh-token`（body 形如 `{"grant_type":"refresh_token","refresh_token":"..."}`） |
| 应用密钥 | `/api/v1/common/secret`、`/api/v1/uaa/mobile/token/secret/app` |
| 密码登录 | `https://mobile-consumer-sapp.chery.cn` + `/iapp/user/loginWithBody2` |
| 验证码（图形/接口） | `/iapp/user/generateValidateCode`、`/iapp/user/sms/send/withImage` |
| 车辆列表 | `/iapp/appUserCar/v2/myCarList` |
| sdk 鉴权 | `/app-vehicle/v1/appKey/sdkAuth` |
| 车控网关 | `https://app-lioncloud.mychery.com` + `/asc/v1/vc/*`、`/sacs/v1/vc/*` |
| 车控结果/状态 | `/asd/v1/vehicle/control/result`、`/asd/v1/rt/data`、`/asd/v1/password/getPublicKey` |
| 车况/行程 | `https://cloudrivechery.mychery.com` + `/cheryAppData/vehicleRealtimeData/getVehicleConditionData`、`/cheryAppData/vehicleTripRecord/*` |
| 远控脚本入口 | `https://cloudrivechery.mychery.com/cheryT15/app/command.do` |
| 用户资料 | `/web/user/current/details`、`/web/user/current/userInfo` |
| 地图 | `https://restapi.amap.com/v3/geocode/regeo`、`.is.autonavi.com/appmaptile` |
| 自有中转 | `https://hajirui-api.dalao.me`、`https://www.dalao.me/c/chery-app` |
| UA | `Hajirui/1.0 (personal car app; +https://hajirui-api.dalao.me)` |
| 请求头字段 | `appId`、`channelCode`、`clientType`、`deviceId`、`sign`、`nonce`、`request-channel`、`userId`、`sdkToken`、`accessToken` |

本地会话以 `hajirui-session` 为键存储（`StoredCredentials` / `StoredVehicle` / `CachedProfile` / `ControlPinStore.Blob`）。车控密码相关：`ControlUnlock(token=…)`、`controlPasswordToken`。

## 3. 车控清单（原样沿用）

`assets/control_catalog.json`，version 1，29 项，四类：

- **energy 能量（9）**：充电启停、充电口盖、充电枪锁、充电深度、电池包加热、电池保温预约、电池均衡、补电、高压电源
- **body 车身（4）**：后门锁、前备厢、电动前备厢、冰箱门
- **cabin 座舱（10）**：遮阳帘、后窗除霜、冰箱、宠物模式、保持温度、一键降温、一键加热、立即备车、快速回家、迎宾接待
- **assist 辅助（6）**：近光灯、迎宾灯、鹰眼功能、预约哨兵、车辆上电启动、临时启动

每项含 `path`（相对车控网关）、`constants`（固定字段）、`fields`（类型 / 必填 / 允许值）、`dangerous` 标记。iOS 端直接读这份 JSON 渲染，所以**增删控制项不用改 Swift 代码**。

## 4. iOS 端映射

| APK 侧 | iOS 侧 |
| --- | --- |
| Compose 登录页（短信/密码双模式） | `LoginView.swift`：Segmented 切换，短信验证码获取、密码登录 |
| okhttp + 拦截器 | `Net.swift`：URLSession + `RequestSpec`（base/path/method/headers/json） |
| `StoredCredentials` | `Session` → `Documents/session.json` |
| `StoredVehicle` / `myCarList` | `loadVehicles()` 递归解析含 `vin` 的对象，按 vin 去重 |
| `control_catalog.json` | `Catalog`，原文件打进 bundle |
| 车控下发 | `runControl()`：常量 ∪ 参数 → JSON body → `lionBase + path`，请求头走 `${sdkToken}/${userId}` 占位符 |
| 无对应 | 新增设置页可整体改写接口 JSON + 请求日志面板（原包没有，用于对症校准） |

事件顺序：登录 → 取到的 `access_token/refresh_token/sdk_token` 递归落盘 → `POST /api/v1/uaa/mobile/token/secret/app` 换 sdkToken → `GET myCarList` → 车控。

## 5. 明确没搬的部分

密码 RSA 加密流程（`getPublicKey` + `/asd/v1/password/check|valid`）、远控结果轮询、行程/行车记录、哨兵告警推送、桌面小组件（`CarWidgetProvider`）、埋点与外观皮肤（`RelayAsset`/`RelayRelease`）。这些都不在主链路上；要补的时候仍然先加接口 JSON、再看日志校准。

## 6. 验证方式

本机没有 macOS / Xcode，也没有已安装的 Debian rootfs（Android 侧只有 toybox，连 bash 都没有），所以本工程**未在本机编译验证**。校验顺序按此走：

1. GitHub Actions `macos-14` 跑一次，产物 `哈基瑞_1.0.8_unsigned.ipa` 非 0 字节 → 编译链成立。
3. 解压 ipa 检查 `Payload/哈基瑞.app/` 内有 `Hajirui`（arm64 Mach-O）、`Info.plist`、`Assets.car`、`control_catalog.json`。
4. 手机自签安装，登录后看「请求日志」里每条 HTTP 的真实返回，按返回调整「接口配置」。