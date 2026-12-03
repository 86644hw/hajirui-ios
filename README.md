# 哈基瑞 iOS（APK → IPA 工程）

APK（Android `.apk`，Kotlin/Compose）和 IPA（iOS Mach-O）是两套完全不同的运行时，**没有能把 APK 直接转成 IPA 的转换器**。能落地的路径只有一条：把这套装到 iOS 上，必须是原生重写，再用你自己的证书签名。

这个工程就是那条路径的成品：**功能对等的 SwiftUI 客户端**，29 项车控全部由 APK 里原封不动的 `control_catalog.json` 驱动，构建产物是一个**未签名 IPA**，你拿去 Sideloadly / Esign / AltStore 用自己的 Apple ID 或 p12 签完就能装。

## 目录

```
Sources/                      SwiftUI 源码（无第三方依赖）
  App.swift                   入口 + 路由
  Models.swift                车控清单 / 会话 / 车辆 / 接口配置
  Net.swift                   HTTP 客户端、JSON 探测、本地存储
  Store.swift                 登录、刷新、车辆、车控下发
  LoginView.swift             短信 / 密码登录
  HomeView.swift              车辆卡片 + 四类车控 + 参数面板
  SettingsView.swift          接口配置（可整体改 JSON）、日志、退出
Resources/
  control_catalog.json        从 APK assets/ 原样搬过来（29 项车控）
  AppIcon.png                 从 APK 图标资源导出（432×432，出包时 sips 放大到 1024）
build_ipa.sh                  一键出未签名 IPA（macOS + Xcode）
project.yml                   XcodeGen 配置（想在 Xcode 里点运行就用它）
.github/workflows/build-ipa.yml  没有 Mac 时，云端免费跑出 IPA
```

## 出包方式 A：没有 Mac（推荐）

1. 新建一个 GitHub 仓库，把**整个 `Hajirui-iOS` 目录内容**推到根目录（`.github`、`Sources`、`Resources`、`build_ipa.sh` 都在根）。
2. 仓库 → Actions → `build-ipa` → Run workflow。
3. 跑完在 Run 页面底部 **Artifacts → hajirui-ipa** 下载，里面就是 `哈基瑞_1.0.8_unsigned.ipa`。
4. 手机自签（下一节）。

## 出包方式 B：有 Mac

```bash
cd Hajirui-iOS
chmod +x build_ipa.sh
./build_ipa.sh            # → build/哈基瑞_1.0.8_unsigned.ipa
```

改包名 / 版本 / 显示名：

```bash
BUNDLE_ID=com.yourid.hajirui APP_DISPLAY=哈基瑞 VERSION=1.0.8 ./build_ipa.sh
```

想直接在 Xcode 里跑：`brew install xcodegen && xcodegen generate && open Hajirui.xcodeproj`（工程已设 `CODE_SIGNING_ALLOWED=NO`，真机调试时改成你自己的 Team）。

## 用你自己的证书签名

### 免费 Apple ID（7 天有效期，每 7 天续签一次）
- **Sideloadly**（Win/Mac）：连手机 → 拖入 `哈基瑞_1.0.8_unsigned.ipa` → 填 Apple ID → Start。Sideloadly 会重签并安装，同时装一个 7 天描述文件。
- 首次安装后到 **设置 → 通用 → VPN与设备管理** 里信任你的开发者证书，再回桌面打开。
- 手机端工具（Esign / 全能签 / Signulous）同理：导入 ipa → 用导入的 p12 + mobileprovision 重签 → 安装。

### 开发者证书（1 年有效期）
1. 把 `哈基瑞_1.0.8_unsigned.ipa` 和你的 `cert.p12`、`dev.mobileprovision` 一起放进 Esign/爱思助手，选「导入证书 → 签名 → 安装」。
2. 关键点：**mobileprovision 的 App ID 必须和 `me.dalao.hajirui` 一致**，否则签名报 `entitlements`/`bundle id` 不匹配。用 Sideloadly/Esign 时可以勾「修改 Bundle ID」自动改；也可以出包时直接指定 `BUNDLE_ID=` 生成对应包名。
3. 装完在 设置 → 通用 → VPN与设备管理 信任证书。

## 首次打开后

1. 登录页填手机号，短信或密码登录（密码登录走 `mobile-consumer-sapp` 的 `/iapp/user/loginWithBody2`）。
2. 登录成功后右上角齿轮 → **设置 → 接口配置**，里面是一份完整 JSON：四个 host、各接口 path、公共请求头、车控请求头、占位符 `${accessToken} ${sdkToken} ${userId} ${phone}`。哪一个接口形态和真实服务不一致，直接改这份 JSON 保存，不用重新出包。
3. **请求日志**里是每一次请求的真实 URL、请求体、状态码和返回 JSON，用来校准字段。
4. 首页按 能量 / 车身 / 座舱 / 辅助 四类列出 29 项控制，点进去填参数 → 执行，走 `https://app-lioncloud.mychery.com` + `control_catalog.json` 里的 `path`。

## 出包方式 C：让 Eta 在本机一键跑完（已内置 `github_build.sh`）

不需要电脑、不需要 Mac：脚本用 GitHub API 建私有仓库、推全部源码、触发 Actions、轮询构建、把成品 IPA 拉回 `/storage/emulated/0/Download/`，失败时自动把编译日志拉回来。

```bash
cd Hajirui-iOS
GH_TOKEN=github_pat_xxx sh github_build.sh
```

令牌最小权限（fine-grained，选自己账号、7 天过期）：
- **Contents: Read and write**
- **Workflows: Read and write**（上传 `.github/workflows/build-ipa.yml` 必需）
- **Administration: Read and write**（建仓库）
- **Actions: Read and write**（触发与取产物）

classic 令牌勾 `repo` + `workflow` 也可。用完随时在 GitHub 设置里删掉。

## 已知边界

- 车辆列表解析是**结构无关**的：递归找带 `vin` 的对象，字段按 `nickName/vehicleName/carName`、`vehicleId` 依次回退。后端换字段名不会崩，最多是显示名变成 VIN。
- 登录返回的 token 同样是递归找 `access_token/accessToken`、`sdk_token/sdkToken`、`refresh_token`、`userId`。服务端换壳也能命中。
- 原 APK 里的 RSA 密码加密（`/asd/v1/password/getPublicKey`）、远控结果轮询（`/asd/v1/vehicle/control/result`）、行车记录（`/cheryAppData/vehicleTripRecord/*`）、埋点、小组件没搬；这些在原包里也是独立模块，不影响主链路车控。
- iOS 端不上架、不联网校验签名，纯自签使用。

## 排错

| 现象 | 处理 |
| --- | --- |
| 云端构建报 `sips: command not found` | runner 不是 macOS，改 `runs-on: macos-14` |
| 安装时 `ApplicationVerificationFailed` | 证书与 bundle id 不匹配，重签时勾选修改 bundle id |
| 打开闪退 | 设置 → 隐私 → 分析与改进 → 分析数据，找 `Hajirui` 开头的崩溃日志；多半是 Info.plist 被签名工具改坏，重装一次 |
| 登录 401/403 | 设置里把 `commonHeaders` 的 `appId` / `channelCode` / `clientType` 按服务端要求补齐，再从日志看返回体 |
| 车控无反应 | 确认 `sdkToken` 已获取（设置页显示「已获取」），车控头里 `${sdkToken}` 已展开 |