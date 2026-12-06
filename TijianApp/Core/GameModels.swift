import Foundation

// MARK: - 主题族与主题目录

enum ThemeFamily: String, Codable, CaseIterable, Identifiable {
    case discipline      // 纪律规训
    case observation     // 监视观察
    case hierarchy       // 阶层奴役
    case creed           // 戒律结社
    case appraisal       // 考评胁迫
    case field           // 执行任务

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .discipline: return "纪律规训"
        case .observation: return "监视观察"
        case .hierarchy: return "阶层奴役"
        case .creed: return "戒律结社"
        case .appraisal: return "考评胁迫"
        case .field: return "执行任务"
        }
    }

    var icon: String {
        switch self {
        case .discipline: return "figure.stand"
        case .observation: return "eyeball"
        case .hierarchy: return "crown"
        case .creed: return "moon.stars"
        case .appraisal: return "chart.bar"
        case .field: return "scope"
        }
    }
}

/// 主题的每个阶段可以发生在卧室或楼道。楼道任务有独立规则：
/// 只在自家无人楼道、不扔垃圾、不见人、不接触任何人。
enum SceneLocation: String, Codable, CaseIterable {
    case bedroom
    case corridor
    case optional

    var displayName: String {
        switch self {
        case .bedroom: return "卧室"
        case .corridor: return "楼道"
        case .optional: return "任选"
        }
    }
}

/// 任务类型决定执行时的校验方式与影像采集方式。
enum TaskKind: String, Codable, CaseIterable {
    case pose        // 姿态定格：计时 + 拍照
    case command     // 口令响应：语音/点击校验
    case service     // 服侍动作：拍照打卡
    case mood        // 自慰/高潮会话：分段计时，主动确认
    case wear        // 衣物处理：脱鞋袜/换装，按衣着清单
    case place       // 放置：楼道/卧室定点放置计时
    case duty        // 差遣：楼道蹲守、暗号、巡行

    var needsTimer: Bool {
        switch self {
        case .pose, .mood, .place, .duty: return true
        default: return false
        }
    }
    var needsPhoto: Bool {
        switch self {
        case .pose, .service, .wear, .place, .duty: return true
        default: return false
        }
    }
}

/// 一条可执行任务。文案由主题定义，执行与校验由引擎统一处理。
struct GameTask: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var instruction: String       // 语音播报 + 烧录字幕
    var kind: TaskKind
    var location: SceneLocation
    var holdSeconds: Int
    var minDepth: Int             // D0–D5
    var minRank: Int              // 需要的最低等级序号
    var photoCount: Int
    var repeatable: Bool          // 是否可重复抽取（低价值任务可重复）

    var estimatedMinutes: Int { max(1, Int(ceil(Double(holdSeconds) / 60.0))) }
}

/// 衣着牌：可自定义"身上有哪些"与每层筹码值。
struct WardrobeSlot: Codable, Identifiable, Hashable {
    var id: String                // outer/shoes/socks/bottom/top/inner/base
    var name: String
    var stake: Int                // 筹码值
    var layer: Int                // 脱衣顺序，越小越先脱
    var isWorn: Bool

    static let defaults: [WardrobeSlot] = [
        WardrobeSlot(id: "outer", name: "外衣", stake: 2, layer: 0, isWorn: true),
        WardrobeSlot(id: "shoes", name: "鞋子", stake: 1, layer: 1, isWorn: true),
        WardrobeSlot(id: "socks", name: "袜子", stake: 2, layer: 2, isWorn: true),
        WardrobeSlot(id: "bottom", name: "下装", stake: 3, layer: 3, isWorn: true),
        WardrobeSlot(id: "top", name: "上装", stake: 3, layer: 4, isWorn: true),
        WardrobeSlot(id: "inner", name: "内衣", stake: 5, layer: 5, isWorn: true),
        WardrobeSlot(id: "base", name: "底衣", stake: 6, layer: 6, isWorn: true),
    ]
}

/// 主题定义，全部数据驱动。新增主题只需追加一条，不改执行代码。
struct ThemeDefinition: Codable, Identifiable, Hashable {
    var id: String
    var family: ThemeFamily
    var name: String
    var subtitle: String
    var icon: String
    var isFlagship: Bool
    var maxDepth: Int                     // 允许的最高 D 级
    var signature: String                 // 专属机制名，例如「位份」「信任」「筹码」
    var upRanks: [String]                 // 上行等级树
    var downRanks: [String]               // 下行等级树
    var secretLines: [String]             // 暗线
    var tasks: [GameTask]
    var eventPool: [String]               // 随机事件，保证重玩新鲜
    var endings: [String]
    var intro: String
    var accentHex: String

    var rankCount: Int { upRanks.count + downRanks.count }

    static func == (lhs: ThemeDefinition, rhs: ThemeDefinition) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// 一次游玩会话。albumID 直接作为加密相册的数据密钥标识。
enum PlayStatus: String, Codable {
    case active, paused, completed, abandoned
}

struct PlaySession: Codable, Identifiable {
    var id: String
    var albumID: String
    var themeID: String
    var familyID: String
    var startedAt: Date
    var updatedAt: Date
    var status: PlayStatus
    var seed: UInt64                       // 随机种子：同一主题每次不同
    var roundIndex: Int                    // 本局第几轮
    var taskIDs: [String]                  // 本局抽到的任务
    var completedTaskIDs: [String]
    var wardrobe: [WardrobeSlot]
    var removedSlotIDs: [String]
    var rankIndex: Int                     // 当前等级序号，正=上行，负=下行
    var depth: Int                         // D0–D5
    var obedience: Int                     // 服从度 0–100
    var shame: Int                         // 羞耻值 0–100
    var signatureValue: Int                // 主题专属数值
    var eventLog: [String]
    var caption: String                    // 时间戳显示名

    static func displayName(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        return "游玩-\(f.string(from: date))"
    }
}

/// 相册索引条目：族 → 主题 → 时间戳 三级结构的中间层。
struct PlayAlbum: Codable, Identifiable {
    var id: String                 // 等于 albumID
    var familyID: String
    var themeID: String
    var themeName: String
    var sessionID: String
    var caption: String
    var startedAt: Date
    var assetIDs: [String]
    var reportIDs: [String]
}
