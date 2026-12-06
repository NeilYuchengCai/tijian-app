# 健康体检中心（本地加密版）

一个可自行侧载的 iOS 原生 App，包含四个模块（体检端 / 医生端 / 报告端 / 影像库），共用一个沙箱，全部影像真加密、离线可用。

## 一、安全架构（真加密，不是标记位）

| 层 | 实现 | 文件 |
|---|---|---|
| 静态数据加密 | AES-256-GCM，逐 1 MiB 块独立认证，随机 nonce 派生；容器 "TJEN" v1 | `Core/CryptoManager.swift` |
| 密钥存储 | 系统钥匙串，`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`（不同步、不迁移、仅解锁后可用） | `Core/KeychainManager.swift` |
| 密钥层级 | 主密钥 → 每相册数据密钥；删相册即销毁数据密钥（加密擦除 / crypto-shredding） | `Core/CryptoManager.swift` |
| 安全删除 | 3 遍 `SecRandomCopyBytes` 覆写 + fsync + 删除，配合密钥销毁 | `Core/CryptoManager.swift: secureWipe` |
| 零明文落盘 | 播放经 `AVAssetResourceLoader` 边解密边喂播放器，磁盘不留明文；临时文件用完即擦 | `Core/EncryptedResourceLoader.swift` |
| 缩略图 | 单独 AES-256-GCM 加密 | `Core/VideoPipeline.swift` |
| 文件保护 | `NSFileProtectionComplete`（entitlements）+ 目录 `completeUnlessOpen` | `TijianApp.entitlements`, `StorageManager.swift` |
| 进入鉴权 | 首次设置 ≥6 位密钥（HMAC-SHA256 + 随机盐存钥匙串），_face ID / Touch ID，5 次失败锁定 30 秒 | `Core/AuthManager.swift` |
| 退出保护 | 切后台即锁；体检端/报告端切换标签需重新验证 | `App.swift`, `Features/RootView.swift` |
| 影像库 | 进入无需密码（独立入口），但删除相册会级联取消进行中的体检并同步删除各端数据 | `Features/Library/LibraryView.swift` |

> 所有照片、视频、缩略图、报告长图/短图、签名、个人信息索引均加密。密钥只在本机钥匙串，开发者（包括打包者）无法在事后解密你的影像。

## 二、功能

- **体检端**：勾选项目 → 完整阅读隐私政策/合规条款 → 勾选"全部已知并同意" → 弹窗手写签名（不签不继续）→ 个人信息表单 + 正脸照 + 1 分钟穿衣展示视频 → 3 分钟全裸真人验证 → 强制等待 3 分钟 → 5 分钟脱衣记录 → 逐项检查。
- **检查项**（可在医生端增删改）：身高、体重、耳鼻喉、足部、肛门（抱腿卧躺 4–5 分钟 + 背身跪姿 5–8 分钟）、性器官（两性）、外科（系统随机报动作，动作间留缓冲）。每项约 5 分钟，含语音引导 + 时长校验，不足自动补拍第二段。
- **全程播报**：`AVSpeechSynthesizer` 中文语音实时引导；同时把引导音合成进视频音轨，并把引导文字烧录进画面（不影响拍摄）。模拟医生口吻。
- **医生端**：按检查时间戳分类相册，逐环节查看加密照片/视频；撰写报告（每项检查情况 + 建议 + 配图帧，自动附正脸照/穿衣/真人核验截图做对比）；生成报告长图 + 多张短图（按来源区块切图，不会切断）；可新增/修改检查项目、步骤、系统播报文案；点"确认检查结束"前本次检查不结束；联网后自动备份元数据与包裹密钥到指定笔记本。
- **报告端**：查看报告长图/短图，预览与导出。
- **影像库**：进入无需密码，按每次检查时间戳建相册；删除相册 = 真删除 + 取消进行中的体检 + 各端同步移除。

## 三、侧载步骤（macOS + Xcode）

前置：一台 Mac、Apple ID（免费开发者即可，7 天有效）、数据线。

1. 把整个 `TijianApp` 文件夹拷贝到 Mac。
2. 双击 `TijianApp.xcodeproj` 用 Xcode 打开。
3. 选中左侧蓝色项目 → `TARGETS` → `TijianApp` → `Signing & Capabilities`：
   - 勾选 `Automatically manage signing`
   - `Team` 选择你的 Apple ID（个人免费团队即可）
   - 如需改 Bundle ID，改 `com.local.tijian.app` 为唯一值（例如加后缀）
4. 目标设备选你的 iPhone，Cmd+R 安装到真机。或 `Product → Archive → Distribute App → Development` 导出 IPA 后用 AltStore / Sideloadly 侧载。
5. 首次在 iPhone 上打开：`设置 → 通用 → VPN与设备管理 → 你的 Apple ID → 信任`。
6. 首次进入会要求设置密钥（≥6 位）；之后可用面容/指纹进入。

> iOS 的"引导式访问"（Guided Access）是系统功能，App 无法强制开启。请在 `设置 → 辅助功能 → 引导式访问` 中自行开启，并在体检端/报告端三击侧键进入。App 内已实现切后台/切标签自动锁定作为补充。

## 四、目录结构

```
TijianApp/
├── TijianApp.xcodeproj/project.pbxproj
├── TijianApp/
│   ├── App.swift                        # 入口 + 切后台锁定
│   ├── Info.plist
│   ├── TijianApp.entitlements
│   ├── Core/                            # 加密、鉴权、存储、音视频、报告、同步
│   └── Features/                        # 四个端 + 引导页
└── README.md
```

## 五、IPA 交付与侧载（已云编译）

`TijianApp-unsigned.ipa` 由 GitHub Actions 的 macOS 云主机编译产出（未签名 ad-hoc），已验证结构完整（含 Mach-O 可执行文件、Info.plist、权限声明、AppIcon 图标）。图标为深色渐变隐私盾牌 + 医疗十字 + 锁形，源文件 `TijianApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`（可用 `gen_icon.py` 重新生成）。包内除图标外没有任何预置图片/视频。仓库：`https://github.com/NeilYuchengCai/tijian-app`（Actions 工作流 `build-ipa.yml`，push 或手动 dispatch 会重新编译 IPA）。

侧载步骤（未签名 IPA 需重签名）：
1. Mac 或 Windows 安装 Sideloadly（Windows 需 iTunes）。
2. 用数据线连 iPhone，Sideloadly 里选 `TijianApp-unsigned.ipa`，填你的 Apple ID（建议专门注册一个免费开发者账号）。
3. 点 Start 重签名并安装；首次打开去 `设置 → 通用 → VPN与设备管理 → 你的 Apple ID → 信任`。
4. 免费签名 7 天有效，到期用 Sideloadly 重签即可；数据都在 App 沙箱里，不会丢。

> 想要真正分发级签名（App Store / TestFlight），需要付费开发者账号的 distribution 证书和描述文件，本地 `xcodebuild archive` 时指定即可。

## 六、备份接收端（可选）

医生端"配置 → 联网备份"填入笔记本上的 HTTP 接收地址，App 会以 POST 发送 JSON：

```json
{
  "packet": {
    "deviceID": "...", "sentAt": "...", "config": {...},
    "albums": [{ "id": "...", "name": "...", "assetCount": 12, "assets": [{ "id": "...", "kind": "video", "duration": 300 }] }],
    "sessions": [{ "id": "...", "status": "completed", "hasVerificationVideo": true }],
    "reports": [{ "id": "...", "entries": [{ "itemName": "身高", "findings": "...", "recommendation": "..." }] }]
  }
}
```

**备份内容严格限定（不会自动流出）：** 只传配置文字（检查项目/步骤/播报话术）、相册与会话的 ID 和计数、报告的检查情况文字与建议，**不含任何照片/视频/缩略图字节、不含文件名、不含个人信息文本（姓名/证件/电话）、不含任何密钥（连包裹后的相册密钥也不传）**。笔记本收到后无法解密任何影像，因为密钥从未离开手机。

报告长图/短图的导出是**用户手动点击**触发的（报告端"导出全部短图"/"直接导出报告长图"/预览页"导出"），App 不会自动上传它们。

已提供开箱即用的接收端 `laptop_receiver.py`（Python 3，无需第三方库）：

```bash
python3 laptop_receiver.py --port 8787 --out ./backup \
  --project-config ./TijianApp/doctor-config.json
```

记下笔记本局域网 IP，在医生端"配置 → 联网备份"填 `http://<笔记本IP>:8787/sync`，保存后点"备份到笔记本"或由配置变更自动触发。每次同步会在 `backup/<设备ID>/` 下写入：
- `sync-<时间戳>.json`：完整元数据（配置、相册、会话、报告索引）
- `changes.log`：可追溯的变更日志（时间、配置版本、项目数、相册数、报告数）

医生端对检查项目/步骤/播报文案的每一次修改，保存后都会经 `syncQuietly()` 自动 POST 到这个地址；笔记本在线即落盘。

**医生修改跨版本不丢（关键）：** 加了 `--project-config` 参数后，接收端每次收到备份都会把医生改过的配置写回 `TijianApp/doctor-config.json`（Xcode 资源）。App 启动时优先读沙箱里的加密配置，其次读这个内置配置，最后才用源码默认值。因此：

- 同一 bundle ID 覆盖安装新 IPA → 沙箱配置保留，修改不丢；
- 换新设备 / 删除 App 重装 → 新 IPA 内置的就是你笔记本备份里的最新配置，修改仍不丢。

注意：`doctor-config.json` 会被接收端覆盖，改完记得重新编译 IPA 才生效；不想写回代码就去掉 `--project-config` 参数。如需把影像本体也纳入备份，可在该接收端扩展上传接口（当前刻意不传影像明文）。

## 七、跨应用影像桥接（预留给维兰德公国）

启动后先播放「维兰德体检中心 / WEILAND HEALTH」品牌动画（轻触可跳过），再进入 App 进入验证（首次设置密钥，之后密钥或指纹/面容），验证通过才到四宫格入口。切到后台会重新回到进入验证。

合作 App（如维兰德公国）接入方式：

1. **深链入口**：`healthtijian://import?source=wieland&album=<可选相册ID>&nonce=<一次性令牌>`。本 App 收到后自动打开「跨应用影像导入」页。
2. **照片传递**：合作 App 把照片存入系统相册（或通过系统分享），用户在本 App 的导入页用系统照片选择器手动勾选（最多 20 张），确认后以 AES-256-GCM 加密写入本机相册；不会自动上传、不会自动备份。
3. **可选择目标**：导入到已有相册或新建相册，附来源与备注标记。
4. 主界面「跨应用影像导入」按钮可随时手动进入同一页面。

> 桥接只走系统相册 + 深链，不开放任何网络上传接口；密钥仍只在本机钥匙串。


## 八、把报告送到维兰德公国（操作步骤）

1. 打开 App → 进入「报告中心」→ 点开某份报告。
2. 在报告详情页找到紫色按钮 **「送到维兰德（加密交接）」**，点它。
3. 系统会生成一个 `.vdlhealth` 交接包（含本次报告长图 + 全部短图），并弹出系统分享面板。
4. 在分享面板里选择「维兰德公国」/「用其他应用打开」→ 选中维兰德。维兰德收到后解析包并加密存入它自己的沙箱。
5. 分享完成或取消后，临时交接包会被安全擦除（覆写后删除），本机不留明文。

> 全程由你手动点击触发，不经过网络、不经过系统相册；交接包只在临时目录短暂存在并加文件保护。

## 九、常见问题

- **进入体检中心后能看到上次没做完的体检吗？** 可以。入口页会显示「存在未完成的体检」卡片，点「继续未完成的体检」直接回到中断时的环节（选择项目/签名/真人验证/检查中等），不会重新建单。
- **医生工作站写报告那里是空的/黑的？** 若该相册对应的体检没有勾选任何检查项目，报告页会显示空状态提示「本次检查未记录任何检查项目」——需要先在体检中心完成项目选择与检查，报告页才会出现可撰写条目。
- **联网备份端在哪？** 就是第六节的 `laptop_receiver.py`，在笔记本上运行；医生端「配置 → 联网备份」填它的地址。它只接收元数据文字，不接收影像。
- **外科检查是随机报动作吗？** 是。每次进入外科检查都会从 20 条机器式口令里随机抽 8 条，播报并烧录成视频字幕，同一场次不重样。
