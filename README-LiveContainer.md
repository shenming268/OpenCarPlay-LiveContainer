# OpenCarPlay-LiveContainer

基于开源 [xmz28/CarWithin](https://github.com/xmz28/CarWithin)（v1.1.1，AGPL-3.0-only）与 [OpenXPlay-Stream](https://github.com/OpenXPlay/OpenXPlay-Stream) 构建的 **iPhone 本机无中继 CarPlay 投屏工具**，专为 **Windows + GitHub Actions 构建**、**SideStore + LiveContainer 侧载** 以及 **OpenXPlay / DiPlay 格式 MFi 凭据（`certificate.p7b` + `identity.pk8`）** 优化。

> 适用环境示例：**iPhone 18 Pro Max（iOS 27）· SideStore + LiveContainer · 长安 CS75 PLUS 第三代 1.5T 尊贵型（12.3 寸 1920×720 梧桐车联）**

---

## 核心特性

1. **免 Mac / 免 OpenSSL 命令行转换**：内置纯 Swift `MFiIdentityImporter`（`CryptoKit` + `Security` + DER ASN.1 解析），直接在 iPhone App 内导入 DiPlay / OpenXPlay 常用的 `certificate.p7b` + `identity.pk8`（也兼容 PEM 私钥或 CarWithin 三文件格式）。
2. **LiveContainer 容器友好**：
   - 默认构建剔除 `ProjectionWidget.appex` 扩展与付费 `wifi-info` 权限，避免容器签名或插件嵌套报错。
   - `AccessoryIdentityStore` 在系统 Keychain 受限（如 LiveContainer `-34018`）时自动降级保存到容器沙盒 `Library/Application Support/MFiIdentity/`（受系统加密保护且不备份）。
3. **长安 CS75 PLUS 第三代（1920×720）一键预设**：在 **设置 → 画面 → 车型快速预设** 中点击「应用长安 CS75 PLUS 三代预设（1920×720）」，自动配置为 `1920×720 (8:3)`、H.264、30 FPS、250mm 图标宽度。
4. **双主力车机输出通道（可一键切换）**：
   - **浏览器投屏**：支持局域网浏览器（HTTP `9888` MSE / HTTPS `9889` WebCodecs）、无线 **CarLife**（移植自 OpenXPlay-Stream）与 **CarLink 直连**。
   - **DiPlay 车机直连**：内置 `_airplay._tcp` Bonjour 自动发现（也支持手动填写车机 IP/端口），让 iPhone 与车机连同一带密码 Wi-Fi/热点即可直连车机端 DiPlay。

---

## 一、Windows 上通过 GitHub Actions 编译 `.ipa`

由于 iOS `.ipa` 必须由 macOS Xcode 编译，在本地初始化仓库后推送到你的 GitHub 仓库即可触发 `.github/workflows/build-livecontainer-ipa.yml` 自动打包：

```powershell
cd C:\Users\Administrator\.gemini\antigravity\scratch\OpenCarPlay-LiveContainer
git remote add origin https://github.com/<你的用户名>/<你的仓库名>.git
git push -u origin main
```

1. 打开 GitHub 仓库的 **Actions → Build LiveContainer Unsigned IPA**，等待构建完成（默认包含 `swift test`、CarLink Direct Rust 静态库编译与 Release 无签名打包）。
2. 在页面底部 **Artifacts** 下载 `opencarplay-livecontainer-unsigned-ipa`，解压得到 `OpenCarPlay-LiveContainer-unsigned.ipa`。

*(如需先立即验证流程，也可先用上游预编译包 [xmz28/CarWithin v1.1.1 Releases](https://github.com/xmz28/CarWithin/releases/tag/v1.1.1) 进行对比测试，但上游包不含 `certificate.p7b` + `identity.pk8` 界面直导与 LiveContainer 沙盒降级逻辑。)*

---

## 二、SideStore + LiveContainer 安装与 iOS 27 注意事项

1. 将 `OpenCarPlay-LiveContainer-unsigned.ipa` 传到 iPhone，在 **LiveContainer** 中导入。
2. **iOS 27 / LiveContainer 关键设置**：
   - 在 LiveContainer 中长按本应用进入设置，若遇到闪退，请关闭 **SDK Version Spoofing（SDK 版本伪装）** 等不必要的注入项。
   - 开启 iPhone **本地网络** 权限与 **无线局域网** 连接（启动本机 CarPlay 必须让 iPhone 先接入一个 Wi-Fi 或车机热点）。
   - **重要边界说明**：本机 CarPlay 依赖调用 iOS 私有框架 `CoreAccessories`（`ACCTransportClient`）发布虚拟 iAP2 配件端点。如果在 **iOS 27 + LiveContainer 容器沙盒** 下出现 `CoreAccessories refused the connection` 或 `iAP2` 无法建立，说明当前 iOS 27 的容器进程权限受限；此时请直接用 **SideStore 占用 1 个原生应用槽位签名安装** 即可绕过容器限制。

---

## 三、导入 MFi 身份（`certificate.p7b` + `identity.pk8`）

> 本仓库不包含任何 MFi 私钥或证书，请自行准备合法配件身份文件。

1. 打开 App，进入右上角 **设置 → MFi 配件身份**。
2. 点击 **选择 certificate.p7b 与 identity.pk8**（支持多选一次导入，也支持分两次先后选择）。
3. App 会自动完成 P-256 公私钥匹配与 ECDSA 签名自检，通过后即提示「已就绪」（在 LiveContainer 下会自动保存至容器沙盒）。
4. 也可把文件放到 App 的 `Documents/IdentityImport/` 目录后点击 **扫描 Documents/IdentityImport 导入**。

---

## 四、长安 CS75 PLUS 第三代 1.5T 尊贵型连接指南

1. **画面预设**：进入 **设置 → 画面**，点击 **应用长安 CS75 PLUS 三代预设（1920×720）**（12.3 寸联屏 `8:3` 宽屏比例，H.264，30 FPS）。
2. **车机输出通道优先级**（因梧桐车联不同批次 OTA 固件开放的互联入口不同，按以下顺序尝试）：
   - **① 无线 CarLife**：若车机带有 CarLife，手机与车机连同一 Wi-Fi / 热点 → App **当前输出** 选 `CarLife` → 打开车机 CarLife → 启动 CarPlay。
   - **② CarLink 直连**：若车机带有 CarLink（ICCOA），连同一 Wi-Fi 后 App 选 `CarLink` 并输入车机配对码。
   - **③ 车机浏览器**：若车机有可用浏览器或工程模式打开网页，App 选 `浏览器`，访问屏幕上显示的 `http://<iPhone-IP>:9888`（或配置 HTTPS 后用 `9889`）。
   - **原厂固件无任何互联/浏览器入口时**：第三代 CS75 PLUS 梧桐车联部分原厂固件高度封闭，可能未开放 CarLife / CarLink / 浏览器；而旧款开源方案 `chansLam/75Play` 仅适用于可自行安装 APK 的旧版车机。若原厂固件全封闭，最稳妥的替代方案仍是外接 USB CarPlay 互联盒子。
3. **声音与锁屏保活**：
   - 声音默认通过 **iPhone 蓝牙直连车机** 播放（CarLife/CarLink 仅传画面与触控）。
   - 锁屏前请到 iPhone **设置 → 通用 → CarPlay → CarWithin / OpenCarPlay** 开启 **锁定时允许 CarPlay**，并在 App 设置开启 **锁屏与后台继续运行**。

---

## 开源许可与致谢

- 本项目整体以 **AGPL-3.0-only** 许可证分发（见 [LICENSE](LICENSE) 与 [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt)）。
- 核心基于 [xmz28/CarWithin](https://github.com/xmz28/CarWithin)，并集成/参考了 [OpenXPlay](https://github.com/OpenXPlay/OpenXPlay)、[OpenXPlay-Stream](https://github.com/OpenXPlay/OpenXPlay-Stream)、[DiPlay](https://github.com/shihabal3amri/DiPlay) 与 [xcertplay](https://github.com/shilapi/xcertplay) 的协议实现。
