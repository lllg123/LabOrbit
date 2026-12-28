# LabOrbit

LabOrbit 面向高校计算机实验课，帮助教师在开课前找出需要处理的座位，帮助学生在保留自己作业的同时恢复课程文件。首个使用场景是 MoonBit 入门课。

**v0.1.0 发布准备**　[更新记录](CHANGELOG.md) · [发布清单](docs/release.md) · [回归结果](docs/regression.md) · [Apache-2.0](LICENSE)

目前从源码运行。已在 Windows 和 Ubuntu CI 验证 Native 工作流。macOS、真实机房共享盘和学生账号策略尚未验证。六座位演示使用模拟数据，真实课堂试用进度见[演练记录](docs/pilot-results.md)。

## 六座位离线演示

先安装含 `moon 0.1.20261104` 的 MoonBit 工具链和原生 C 编译器。首次获取源码和依赖时需要联网。已有仓库可在根目录从 `moon update` 开始。演示无需模型或学生名单。每次指定一个不存在的输出目录。

```sh
git clone https://github.com/lllg123/LabOrbit.git
cd LabOrbit
moon update
moon build --target native
moon run examples/classroom -- local/six-seats
```

打开输出目录的 `classroom.html` 查看结果，或用 `classroom.csv` 核对明细。详见[回放场景与预期结果](examples/classroom/README.md)。

## 师生试用

先阅读[试用方案](docs/pilot.md)，再按[教师指南](docs/teacher.md)发布材料，按[学生指南](docs/student.md)领取和回传。单机演练与六座位回放使用独立目录，均可不配置 AI。

## 本地运行

安装 MoonBit 工具链和可用的原生 C 编译器后，在仓库根目录运行以下命令。本地验证使用 MoonBit 编译器 `0.10.20+65efd5b93`。

```sh
moon update
moon check --target native
moon test --target native
moon build --target native
moon run cmd/laborbit -- --help
```

不传参数或传入 `-h`、`--help` 均会打印帮助。文件或数据错误返回退出码 1，无效参数返回 2。错误写入标准错误流。

## 导入六台设备并更新 A04

在仓库根目录依次执行以下命令。第一条读取[初始清单](fixtures/room-a/base.json)，第二条叠加[更新文件](fixtures/room-a/update.json)并只显示 A 机房。

```sh
moon run cmd/laborbit -- inventory fixtures/room-a/base.json
moon run cmd/laborbit -- inventory --room A fixtures/room-a/base.json fixtures/room-a/update.json
```

两次都应输出 6 台设备。第二次输出中，`pc-04` 的 `moon` 版本从未知变为 `0.1.20261104`。命令按文件顺序在内存中合并，最后按机房、座位排序输出 JSON。不会修改输入文件，也不会跨进程保存状态。需要保存时，将成功输出重定向到一个新文件，下次作为首个输入。

每份文件是 UTF-8 JSON 数组。下面是一台设备的完整记录。

```json
[
  {
    "device_id": "pc-04",
    "room": "A",
    "seat": "A04",
    "os": "Windows 11",
    "software": [{"name": "moon", "version": "0.1.20261104"}]
  }
]
```

- 同一文件内 `device_id` 全局唯一。后续文件以该编号整条替换设备记录，保留未提及的设备。重复导入同一文件不会增加设备数。
- 同一机房内座位唯一。按每批更新后的分配检查冲突，支持在同一文件中交换座位。用 `fixtures/room-a/conflict.json` 代替初始清单可看到 A07 冲突及两条记录的编号，整批拒绝导入。
- `software` 是必填数组，每台设备上的软件名唯一。版本字段缺失或为 `null` 表示版本未知，输出时省略该字段。空数组表示本次没有软件记录。字符串字段不能为空或带首尾空白。

在 MoonBit 中，可用 `Inventory::new()` 建立清单，调用 `with_snapshot(source)` 返回更新后的清单，再用 `devices(room="A")` 查询。可运行示例见[接口测试](inventory_test.mbt)。

## 创建和发布课程模板

可从[入门课模板](examples/moonbit-intro/template.json)开始，也可用第一条命令生成草稿。下例在仓库根目录执行，`local` 是不纳入 Git 的本地发布目录。

```sh
moon run cmd/laborbit -- template new moonbit-intro 1.0.0 starter-1 0.1.20261104
moon run cmd/laborbit -- template validate examples/moonbit-intro/template.json
mkdir local
moon run cmd/laborbit -- template publish examples/moonbit-intro/template.json local
```

前两条命令向标准输出导出 JSON。发布命令在已有目录中独占创建 `moonbit-intro@1.0.0.json`。再次发布同一课程和版本会失败，修改内容后需另设 `template_version`。课程标识和两个版本字段限 1–80 个 ASCII 字母、数字、点、下划线或连字符，首尾不能是点。

格式版本 `schema_version` 固定为 1，`resource_version` 单独标识配套资源。检查项按模板顺序排列，每个键只能出现一次，至少一项为必需项。示例要求 `moon.version` 精确匹配、`workspace` 是目录，建议 `os` 为 Windows。系统也可选 Linux 或 macOS。模板只描述要求，不接受可执行命令。

## 采集本机环境

按设备编号、机房、座位和工作目录传参。以下命令把当前目录作为实验工作目录，直接查看结果时可去掉重定向部分。

```sh
moon run cmd/laborbit -- probe pc-01 A A01 . > local/probe.json
moon run cmd/laborbit -- inventory local/probe.json
```

`probe` 输出只含一条记录的 UTF-8 JSON 数组。系统字段为操作系统家族，`observed_at_ms` 是用十进制字符串表示的 Unix 毫秒时间。工作目录只检查是否为目录，不写入文件，也不记录路径。工具探测只运行固定的 `moon version`，从首行提取三段数字版本，超时设为 5 秒。

| 字段 | 可用值 |
|---|---|
| `moon_status` | `ok`、`missing`、`timeout`、`unparseable`、`failed` |
| `workspace_status` | `directory`、`missing`、`not_directory`、`unknown` |

即使工具缺失也会导出快照。没有安装 MoonBit 的机器需直接运行已构建的 `laborbit` 可执行文件。资产查询只保留清单字段，且按设备整条替换。探测只采集 `moon`，因此请保留原始快照，避免把查询结果覆盖回完整的软件台账。

## 单机自检与离线复查

现场自检只需要模板、设备编号、机房、座位和工作目录。复查直接使用保存的探测文件，不再采集本机状态。

```sh
moon run cmd/laborbit -- self-check examples/moonbit-intro/template.json pc-01 A A01 .
moon run cmd/laborbit -- check examples/moonbit-intro/template.json local/probe.json
moon run cmd/laborbit -- check examples/moonbit-intro/template.json examples/moonbit-intro/timeout.json
```

最后一条使用合成的 A05 超时样例，预期总状态为 `unknown`，首项原因码为 `moon_timeout`。每份报告保留模板和资源版本、原始采集时间、设备与座位信息。检查项按模板顺序列出期望值、实测值、原因码和中文处理建议。

| 判定 | 对总状态的影响 |
|---|---|
| 必需项明确不符，如工具缺失、版本不匹配或目录不存在 | `fail`，优先于证据不足 |
| 必需项证据不足，如采集超时或输出无法解析 | 没有明确失败时为 `unknown` |
| 建议项不匹配或无法核实 | 单项显示 `warning`，计入 `warning_count` |
| 所有必需项符合 | `pass`，可能仍有建议项告警 |

命令成功生成报告时退出码为 0，自动化流程应读取 JSON 的 `status`。当前只验证模板中列出的环境要求，请用 `starter` 同时验证资源完整性和示例运行。

## 机房批次与回执

先创建 `local` 目录。第一条命令固定课次 intro、任务 first、第 1 轮、A 机房名单和模板。第二条汇总六份合成回执。

```sh
moon run cmd/laborbit -- session intro first 1 A fixtures/room-a/base.json examples/moonbit-intro/template.json > local/batch.json
moon run cmd/laborbit -- aggregate local/batch.json fixtures/receipts/a01.json fixtures/receipts/a02.json fixtures/receipts/a03.json fixtures/receipts/a04.json fixtures/receipts/a05.json fixtures/receipts/a06.json
moon run cmd/laborbit -- receipt local/batch.json local/probe.json
moon run cmd/laborbit -- aggregate-snapshots local/batch.json local/probe.json
```

样例中 A04 模拟资源缺件，A06 只回报上次课。预期 5/6 回报，2/6 通过。按座位查看 `seats` 和 `issues`。同设备取最新时间，同一时刻优先保留失败。损坏文件列入 `damaged`，错班、旧轮次与版本不符列入 `ignored`。原始快照不带课次，后两条命令会将其绑定至所选批次，仅用于确定来自本轮的快照。跨轮次收集请保存并汇总已绑定的回执。

## 打包和验证课程资源

从已有的素材目录中逐个指定要发布的相对路径，避免打包构建缓存或学生文件。发布目录须已存在。

```sh
moon run cmd/laborbit -- pack examples/moonbit-intro/template.json examples/moonbit-intro/resources local moon.mod moon.pkg start.mbt start_test.mbt course.json
moon run cmd/laborbit -- verify local/moonbit-intro@starter-1.bundle.json examples/moonbit-intro/resources
```

包内保存模板、文件大小、SHA-256 摘要及 Base64 编码的内容。单独执行 `verify BUNDLE` 校验包，指定目录时再核对清单内的文件。使用斜杠分隔路径，每段仅允许 ASCII 字母、数字、点、连字符和下划线，拒绝隐藏文件、符号链接和越界路径。相同课程及资源版本不可覆盖，新版请更新模板的资源版本。校验用于检测损坏，发布目录应由教师控制。

## 发布任务、学生领取与回报

沿用前面生成的批次和资源包。教师执行第一条命令并将任务文件和对应资源包放在只读共享目录。学生执行第二条，将回执交给教师。最后一条在教师端汇总，示例中 1 台已领取、5 台未领取。

```sh
moon run cmd/laborbit -- publish local/batch.json local/moonbit-intro@starter-1.bundle.json local
moon run cmd/laborbit -- claim local/intro@first@1.task.json local/moonbit-intro@starter-1.bundle.json pc-01 local/pc-01 > local/pc01.json
moon run cmd/laborbit -- deliveries local/intro@first@1.task.json local/pc01.json
```

任务固定完整模板、资源包摘要和目标座位。按课次、任务、轮次独占发布。每台机器为每门课使用单独的受管目录，同一目录内依次领取。复制和校验完成后更新 `current.json`，其数组末项是当前版本的目录名。该目录内含 `template.json` 和 `resources/`。学生作业应另存。重复领取会核验已装内容，旧任务再次到达不会切回旧版。中断可能留下未启用的暂存目录。

命令生成领取回执即返回 0，查看 `status` 区分 `received`、`failed` 和非目标设备的 `skipped`。教师端将未回报列为 `pending`，同一任务成功回执优先，损坏、非目标或其他任务的回执列入 `rejected`。领取统计与环境检查结果分别计算。

## 在独立副本中验证教师示例

沿用领取步骤生成的任务和工作目录。确认教师资源来源可信后执行以下命令。

```sh
moon run cmd/laborbit -- starter local/intro@first@1.task.json local/moonbit-intro@starter-1.bundle.json pc-01 local/pc-01 --confirm > local/starter.json
moon run cmd/laborbit -- aggregate local/batch.json local/starter.json
```

命令核对当前任务、本机环境及受管资源，然后从已校验的包还原临时副本，依次运行 `moon check` 和 `moon test`，每步限时 60 秒。副本隔离构建文件，执行权限仍为当前用户。复用 `examples/moonbit-intro/resources` 中的起始项目。缺少确认参数时不运行。

报告保留 `checks`、执行阶段 `stage` 和原因码 `starter_reason`，不包含原始日志。示例失败时总状态为 `fail`，超时或无法执行时为 `unknown`。请使用此回执统计完整就绪情况，旧版 `receipt` 仅反映环境检查。

## 预览与恢复

先执行第一条命令检查 `changes`。如果决定取消，到此停止即可。确认可恢复所列文件且信任教师示例后，再执行第二条。

```sh
moon run cmd/laborbit -- repair local/intro@first@1.task.json local/moonbit-intro@starter-1.bundle.json pc-01 local/pc-01
moon run cmd/laborbit -- repair local/intro@first@1.task.json local/moonbit-intro@starter-1.bundle.json pc-01 local/pc-01 --confirm
```

只处理当前任务的模板和文件清单。学生练习请另存，避免直接编辑受管文件。预览不写盘，确认后按当时的差异执行。先备份被替换的文件，再补齐缺件并复检。成功时返回 `repaired` 和备份目录名，按 `plan.json` 的零起始下标对应 `old-N`。复检失败时恢复原内容并撤销新增文件，返回 `rolled_back`。文件已一致时返回 `unchanged`。系统依赖异常时请联系管理员。恢复期间请勿同时领取或编辑文件，断电或进程被强制终止后需人工检查备份。

## 离线解释错误

`explain` 读取含 `checks` 的单机自检报告或教师示例回执。第二个参数可单独指定学生练习的错误码，例如 `compile_error`、`dependency_conflict`、`test_failed` 或 `run_timeout`。以下三份合成报告展示相同编译错误在不同版本证据下的处理建议。

```sh
moon run cmd/laborbit -- explain local/starter.json
moon run cmd/laborbit -- explain fixtures/errors/matched.json compile_error
moon run cmd/laborbit -- explain fixtures/errors/mismatch.json compile_error
moon run cmd/laborbit -- explain fixtures/errors/timeout.json compile_error
```

每项提示包含原因、验证步骤和求助条件。版本一致时先查错误位置，版本不符时核对工具链，证据不足时先补充版本信息。此命令只读取结构化报告，不解析学生源码或原始日志，不联网、不执行修复，也不改变设备就绪结果。

## 自愿使用 AI 辅导

默认只预览，`explain` 始终离线。使用兼容 Chat Completions 的服务时，在当前终端配置 `LABORBIT_AI_URL`（完整 HTTPS 地址，本机测试也支持 `http://127.0.0.1:端口/路径`）、`LABORBIT_AI_MODEL` 和 `LABORBIT_AI_KEY`。密钥仅用于认证请求头，请勿写入地址或报告。

```sh
moon run cmd/laborbit -- tutor fixtures/errors/mismatch.json
moon run cmd/laborbit -- tutor fixtures/errors/mismatch.json --confirm PREVIEW_DIGEST
```

第一条显示目标地址、请求正文和本地建议。检查内容后，愿意发送才将第二条的 `PREVIEW_DIGEST` 替换为本次预览中的 `confirm` 值。地址、模型或正文变动会使原确认码失效。只取允许的错误码、课程要求和版本信息，不附设备编号、学生标识、代码或原始日志。缺少密钥、超时或服务异常时读 `local` 中的离线说明。模型回答仅显示，请自行验证。

## 按匿名学习编号记录进度

每个事件记录批次、指定练习、匿名编号、当时的座位和检查点。以下示例中，`twice` 是练习标识。练习验证由教师或课程验证程序完成，`event` 只记录结果。不要使用真实姓名或学号。

```sh
moon run cmd/laborbit -- event local/batch.json twice s01 A01 start
moon run cmd/laborbit -- event local/batch.json twice s01 A04 verified
moon run cmd/laborbit -- event local/batch.json twice s01 A04 complete
moon run cmd/laborbit -- progress local/batch.json twice fixtures/progress/roster.json fixtures/progress/events.json > local/progress.json
```

前三条各输出一个事件，可另存成文件。最后一条读取合成样例，也可传入多份单事件或数组文件。课次、任务和练习相同时，按匿名编号合并，不要求座位相同。收到开始、验证通过和完成三项证据才计为完成。教师示例通过不计入学生进度。名单为 JSON 字符串数组，传 `-` 表示没有名单，此时 `total` 为 null，只报人数。

## 导出教师报表

在上一步得到 `local/progress.json` 后，使用同一批次的回执和 A04 复检记录。命令从标准输出生成独立 HTML 或 UTF-8 CSV。请将包含学习编号的实际报表保存在受控目录。

```sh
moon run cmd/laborbit -- report html local/batch.json local/progress.json fixtures/receipts/a01.json fixtures/receipts/a02.json fixtures/receipts/a03.json fixtures/receipts/a04.json fixtures/receipts/a05.json fixtures/receipts/a06.json fixtures/progress/a04-recheck.json > local/classroom.html
moon run cmd/laborbit -- report csv local/batch.json local/progress.json fixtures/receipts/a01.json fixtures/receipts/a02.json fixtures/receipts/a03.json fixtures/receipts/a04.json fixtures/receipts/a05.json fixtures/receipts/a06.json fixtures/progress/a04-recheck.json > local/classroom.csv
```

示例应显示就绪 3/6、未回报 1/6、开始 3/5、验证通过 2/5、完成 2/5。A04 的缺件在当前问题中影响 0 台，本课累计影响 1 台。当前状态以本轮最新回执为准，历史问题按课次、机房、课程及名单内的设备和原因去重。累计只覆盖输入文件，请同时保留初检和复检回执。学习人数从独立名单计算，无名单或空名单时不显示比例。

## 第一堂课如何演示

假设 A 机房有六个座位。教师希望在上课前确认每台机器能否运行同一个起始项目。学生在课中修改自己的练习，起始项目与作业分开存放。

| 阶段 | 操作者与动作 | 预期输出 |
|---|---|---|
| 课前登记 | 机房管理员核对座位、设备编号、系统和软件版本 | A01 至 A06 各绑定一台设备，缺失的版本标为未知 |
| 发布实验 | 教师选择 A 机房，指定 MoonBit 版本、起始项目和示例测试，发布任务 | 一份固定课程版本和资源版本的任务清单，目标为六台设备 |
| 领取与自检 | 学生领取任务，检查工具链，在独立副本运行示例 | 本机显示检查结果和下一步建议，向教师提交本轮回执 |
| 查看异常 | 教师汇总回执，确认需要帮助的座位 | A01、A02 就绪，A03 版本不符，A04 缺文件，A05 采集超时，A06 未回报 |
| 分别处理 | 管理员核对 A03 版本、排查 A05 和 A06。A04 学生先预览，再确认恢复缺件 | A04 只补齐课程文件，保留学生修改过的练习。其余座位等待新的检测结果 |
| 复检 | A04 学生重新运行示例，教师刷新座位表 | 就绪从 2/6 变为 3/6，重复回执不影响计数 |
| 课中与课后 | 学生查看本地错误解释，可选用 AI 辅导。教师汇总练习进度与高频问题 | 练习完成按学生计数，设备就绪按座位计数，换座不重复计算 |

首版采用 MoonBit 原生命令行工具、共享目录或离线文件和本地报表。系统软件变更由机房管理员处理。教师发布的资源和示例限于课程范围，真实名册、学生源码和原始日志不进入公开示例。

详见[提交计划与验收样例](docs/commit-plan.md)。
