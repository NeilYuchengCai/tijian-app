import Foundation

extension SystemConfig {
    /// Built-in examination protocol. Doctor console can edit every field;
    /// edits are persisted and synced to the laptop on next network access.
    static let `default` = SystemConfig(
        version: 1,
        items: [
            CheckItem(
                id: "height", name: "身高", category: "基础体征",
                summary: "测量直立身高，记录晨间与晚间差异，评估骨骼发育与体态。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "h1", title: "准备", instruction: "请面向镜头自然站立，双脚并拢，脚跟、臀部、肩胛骨与后脑尽量贴近测量板。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h2", title: "直立测量", instruction: "保持身体挺直，双眼平视前方，深吸气后缓慢呼气，不要踮脚或低头，维持姿势。", holdSeconds: 90, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h3", title: "侧面观察", instruction: "请缓慢转向右侧，展示脊柱生理曲线与站立姿态，让镜头完整记录侧面轮廓。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h4", title: "转身复测", instruction: "转向左侧，再次展示侧位体态，随后回到正面，等待提示音确认。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 0
            ),
            CheckItem(
                id: "weight", name: "体重", category: "基础体征",
                summary: "称量体重并观察体脂分布，配合身高计算 BMI，记录呼吸起伏。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "w1", title: "上秤", instruction: "请赤足平稳站上体重秤中央，双脚平均受力，双手自然垂于身体两侧。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w2", title: "静态读数", instruction: "保持静止，平稳呼吸，等待数值稳定，不要晃动或用手扶任何物体。", holdSeconds: 90, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w3", title: "正面体态", instruction: "请正面朝向镜头，展示胸腹与四肢的脂肪分布情况，便于综合评估。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w4", title: "背面体态", instruction: "缓慢转身背向镜头，展示背部与臀部轮廓，随后转回，检查结束。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 1
            ),
            CheckItem(
                id: "ent", name: "耳鼻喉", category: "五官",
                summary: "在镜头前依次展示耳廓、外耳道、鼻腔、咽喉与颈部，观察有无红肿、分泌物或异常隆起。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "e1", title: "耳部左侧", instruction: "请将左侧耳廓对准镜头，用手轻轻向后上方牵拉耳廓，充分暴露外耳道口，保持不动。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e2", title: "耳部右侧", instruction: "换右侧，同样牵拉耳廓展示外耳道，让镜头能看清耳屏与耳甲腔。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e3", title: "鼻腔", instruction: "请面向镜头，头部微微后仰，用手指轻扶鼻尖向上，展示两侧鼻腔内部，缓慢吸气呼气。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e4", title: "咽喉", instruction: "张大嘴发“啊”，舌尖自然放平，充分暴露咽部与扁桃体区域，保持十秒后放松。", holdSeconds: 50, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e5", title: "颈部", instruction: "抬头并左右转头，展示颈部前方与两侧，观察甲状腺区域有无肿大或压痛。", holdSeconds: 40, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 2
            ),
            CheckItem(
                id: "foot", name: "足部", category: "四肢",
                summary: "展示足背、足底、趾甲与足弓，检查有无拇外翻、真菌感染、鸡眼与静脉曲张。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "f1", title: "足背", instruction: "请坐稳，将双脚抬起脚背朝向镜头，左右各停留，展示趾甲颜色与足背皮肤。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f2", title: "足底", instruction: "翻转脚掌让足底正对镜头，充分展示足弓弧度、足跟与跖骨球部位。", holdSeconds: 80, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f3", title: "趾缝", instruction: "逐一分开脚趾，让镜头看清趾缝，观察有无糜烂、脱皮或异味相关改变。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f4", title: "站立足弓", instruction: "请站立，双脚与肩同宽，展示负重状态下的足弓与踝关节，随后踮脚再放下。", holdSeconds: 80, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 3
            ),
            CheckItem(
                id: "anal", name: "肛门", category: "隐私部位",
                summary: "分两个体位观察肛周皮肤、括约肌张力与有无痔、裂、瘘、脱垂等异常。全程单人进行。",
                minVideoSeconds: 780, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "a1", title: "准备与润滑说明", instruction: "请在铺好一次性垫的平面上就位，放松心情。检查以观察为主，如有不适请立即中止并告知。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                    CheckStep(id: "a2", title: "抱腿卧躺位", instruction: "请仰卧，双手抱住双膝向胸前收拢，充分暴露肛周，保持这个姿势，缓慢正常呼吸。", holdSeconds: 300, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a3", title: "卧躺细节展示", instruction: "维持抱腿姿势，轻轻分开臀部，让镜头完整看到肛周皮肤与皱褶，观察有无外痔、裂口或肿物。", holdSeconds: 180, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a4", title: "转换为跪姿", instruction: "请缓慢转为背部朝向镜头的跪姿，双膝分开与肩同宽，胸部贴近床面，臀部自然抬高。", holdSeconds: 120, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "a5", title: "背身跪姿观察", instruction: "保持背身跪姿撅起臀部，双手向后轻轻分开臀部，让镜头从后方完整观察肛门状态与括约肌情况。", holdSeconds: 300, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a6", title: "收尾", instruction: "缓慢恢复舒适姿势，检查即将结束，等待医生工作站确认。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                ],
                isEnabled: true, sortIndex: 4
            ),
            CheckItem(
                id: "genital", name: "性器官", category: "隐私部位",
                summary: "两性通用外生殖器自查流程：依次展示外阴/阴茎阴囊、皮肤黏膜、分泌物与腹股沟，观察有无皮疹、溃疡、肿块或异常分泌物。全程单人进行。",
                minVideoSeconds: 360, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "g0", title: "体位说明", instruction: "请面向镜头站立或平躺，双腿适度分开。本项仅做外观观察，若感到不适请立即停止。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                    CheckStep(id: "g1", title: "外阴整体观察（女性）/ 阴茎阴囊整体观察（男性）", instruction: "请正对镜头，用手轻轻分开大阴唇展示大小阴唇、阴蒂及阴道口周围；男性请将阴茎与阴囊自然暴露，展示整体外观。", holdSeconds: 90, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g2", title: "皮肤黏膜细节", instruction: "靠近镜头，让灯光充分照亮，展示皮肤与黏膜颜色，观察有无红斑、丘疹、溃疡、白斑或赘生物。", holdSeconds: 80, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g3", title: "分泌物与开口", instruction: "请用指尖轻拭并展示分泌物性状（颜色、量、气味相关外观），男性请轻轻上翻包皮展示冠状沟与尿道口。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g4", title: "腹股沟与周边", instruction: "请将镜头移向两侧腹股沟，咳嗽或轻微用力，展示有无包块或膨出，随后回到正面。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 5
            ),
            CheckItem(
                id: "surgery", name: "外科", category: "运动系统",
                summary: "由系统随机报出动作指令，检查关节活动度、肌力、平衡与协调性，每个动作之间留有缓冲时间。",
                minVideoSeconds: 420, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "s1", title: "立正与旋转", instruction: "请站直，双臂自然下垂，按口令向左转、向右转，展示躯干旋转幅度。", holdSeconds: 45, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "s2", title: "上肢活动", instruction: "请依次完成：双臂前平举、侧平举、上举，然后双手背后交叉，动作到位后停留。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s3", title: "下肢活动", instruction: "请原地高抬腿十次，随后左腿、右腿分别向后踢腿，注意保持平衡。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s4", title: "深蹲", instruction: "双脚与肩同宽，缓慢下蹲至大腿与地面平行，再站起，重复五次，膝盖不要内扣。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s5", title: "平衡与协调", instruction: "请单脚站立十秒后换脚，随后闭眼原地踏步，展示平衡能力。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "s6", title: "床上动作", instruction: "请在床上平躺，完成仰卧起坐三次，随后俯卧做小燕飞三次，展示腰背肌力。", holdSeconds: 75, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s7", title: "缓冲与收尾", instruction: "请平躺放松，调整呼吸，动作检查即将结束，等待医生工作站确认。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                ],
                isEnabled: true, sortIndex: 6
            ),
        ],
        privacyPolicy: """
        隐私政策与数据承诺

        1. 本应用全部照片、视频与缩略图仅保存在本机沙箱内，不会自动上传、不会自动备份、不会流出 App。仅在你手动点击"导出"报告长图或短图时，才会把报告图片交给你自己选择的目标。联网备份功能只传输配置文字、ID 与计数、报告文字，绝不传输影像字节、文件名或个人身份信息，也绝不传输任何解密密钥。
        2. 所有照片、视频、缩略图、报告与签名均使用 AES-256-GCM 逐块真加密；密钥存放于系统钥匙串，标记为“仅本机、解锁后可用”，不会同步或迁移。
        3. 影像在播放时按需解密到内存，不在磁盘留下明文缓存；播放结束即安全擦除临时文件。
        4. 删除相册会先销毁该相册的数据密钥（加密擦除），再覆写并删除所有文件，同时取消正在进行的体检，各端同步移除。
        5. 进入体检中心与报告中心无需密码；退出这两个模块时需要密钥或生物识别验证，且可随时取消并留在当前模块。
        6. 你可以随时导出自己的全部数据；本应用不会在未经你确认的情况下联网传输任何影像。
        """,
        complianceText: """
        体检合规与知情同意

        · 本次检查为自愿参与的个人健康自查，你可以随时中止。
        · 检查全程由本人独立完成，影像仅用于生成个人报告。
        · 请如实填写个人信息，确保影像清晰、完整，以便医生工作站作出准确判断。
        · 检查结果不构成医疗诊断；如有异常，请前往正规医疗机构就诊。
        · 未满法定成年年龄者禁止使用本应用。
        · 所有影像为高度敏感个人信息，请妥善保管设备与密钥。
        """,
        guidanceVoice: "zh-CN",
        updatedAt: Date()
    )
}
