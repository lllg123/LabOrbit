# 教师指南 · 第一次 MoonBit 上机课

先用一台电脑扮演教师和学生，跑通后再分发。示例使用 A 机房合成数据，模拟 A01 一个座位，预期设备就绪 1/6、练习完成 1/5。要查看六座位故障演练，请用[课堂回放](../examples/classroom/README.md)。

## 课前准备

1. 在仓库根目录使用 PowerShell 7.4 或更新版。运行 `moon version` 核对入门模板要求的 `0.1.20261104`。新装环境先联网运行 `moon update` 和 `moon build --target native`。学生端只需构建好的同平台程序、MoonBit 工具链及课程依赖。上课前检查离线运行条件。
2. 试跑使用全新目录 `local/pilot-01`。若已存在，教师和学生两份指南都换用相同的新目录名。已发布版本不会覆盖。练习不需要 AI，保持三个 `LABORBIT_AI_*` 变量未设置，跳过 `tutor`。
3. 如需真实试用，先按[试用方案](pilot.md)说明数据范围，准备匿名名单、设备清单和教师审核过的模板。用实际机房、课次、任务与轮次替换示例值，每次新课设新课次编号。

## 发布并交接


```powershell
New-Item -ItemType Directory -Path local/pilot-01/outbox,local/pilot-01/returns,local/pilot-01/student/inbox | Out-Null
Copy-Item _build/native/debug/build/cmd/laborbit/laborbit.exe local/pilot-01/laborbit.exe
Copy-Item local/pilot-01/laborbit.exe local/pilot-01/student/
$lab = ".\local\pilot\laborbit.exe"
$out = "local/pilot-01/outbox"
$template = "examples/moonbit-intro/template.json"
& $lab template validate $template
& $lab session intro first 1 A fixtures/room-a/base.json $template > "$out/session.json"
& $lab pack $template examples/moonbit-intro/resources $out moon.mod moon.pkg start.mbt start_test.mbt course.json
& $lab publish "$out/session.json" "$out/moonbit-intro@starter-1.bundle.json" $out
Copy-Item "$out/*.json" local/pilot-01/student/inbox/
```

检查 `outbox` 中的批次、任务与资源包，只有这三份 JSON 和可信程序需要交给学生。请勿分发教师名单、其他人的回执或密钥。示例最后一行模拟离线复制。实际机房可用只读共享目录，或把文件复制到学生端同级的 `inbox`。回传目录与发布区分离，每人只交本人的文件。

现在按[学生指南](student.md)领取、运行和回传。未收齐回执时也可以先汇总，未回报不会被当成故障。

## 回收与核对

回到仓库根目录。以下命令读取一台设备的返回文件。多设备时把同类文件逐个追加到对应命令末尾。保留初检和复检两份检查回执，不要用同名覆盖。

```powershell
$lab = ".\local\pilot\laborbit.exe"
$s = "local/pilot-01/outbox/session.json"
$r = "local/pilot-01/returns"
& $lab deliveries local/pilot-01/outbox/intro@first@1.task.json "$r/pc01-claim.json"
& $lab aggregate $s "$r/pc01-check.json" > local/pilot-01/seats.json
& $lab progress $s twice fixtures/progress/roster.json "$r/s01-start.json" "$r/s01-verified.json" "$r/s01-complete.json" > local/pilot-01/progress.json
& $lab report html $s local/pilot-01/progress.json "$r/pc01-check.json" > local/pilot-01/report.html
& $lab report csv $s local/pilot-01/progress.json "$r/pc01-check.json" > local/pilot-01/report.csv
```

- `deliveries` 表示是否领取。示例有 1 台已领取、5 台未领取。`seats.json` 反映本轮实际就绪情况。
- 打开 `local/pilot-01/report.html`，核对 A01 就绪、A02–A06 未回报。CSV 中核对开始、验证、完成均为 1/5。练习换座时保持同一匿名编号，起始示例通过不能代替练习验证。
- 检查 `ignored` 和 `damaged`。错班或旧回执需核对课次、任务和轮次，损坏文件请从学生端重新复制，切勿改写状态。按原因码定位座位时，当前值看本轮最新结果，累计值取决于提供的历史文件。
- 结束后按[试用方案](pilot.md)处理退出请求、清理副本和限制报表访问。
