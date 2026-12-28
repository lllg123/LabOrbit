# 学生指南 · 领取、求助与交回结果

以下命令在 Windows PowerShell 7.4 或更新版中执行。教师已准备好入门课材料。机房示例使用设备 `pc-01`、座位 `A01`、匿名学习编号 `s01`，请同时替换命令和文件名中的示例值。换座后用新的设备和座位，保留原学习编号。

## 1. 领取并验证

本机演练从仓库根目录开始。使用单独的学生机时，将教师提供的程序和 `inbox` 放在一个新的可写目录中，进入该目录后跳过第一行。只运行教师确认过的资源。独立副本仍拥有当前用户的执行权限。

先执行到查看领取结果，确认 `status` 为 `received` 再运行 `starter`。

```powershell
Set-Location local/pilot-01/student
$task = "inbox/intro@first@1.task.json"
$bundle = "inbox/moonbit-intro@starter-1.bundle.json"
.\laborbit.exe verify $bundle
.\laborbit.exe claim $task $bundle pc-01 workspace > pc01-claim.json
Get-Content pc01-claim.json -Encoding utf8
.\laborbit.exe starter $task $bundle pc-01 workspace --confirm > pc01-check.json
Get-Content pc01-check.json -Encoding utf8
```

检查 `status` 和 `starter_reason`。预期为 `pass`、`passed`。若为 `skipped`，请让教师核对设备编号。若为 `unknown`，先复检。若版本不符或缺工具，交给管理员处理。请保留原回执，重试时另取文件名。

## 2. 本地求助、恢复与练习

下面第一条模拟练习报错时的离线求助，用 `Get-Content advice.json -Encoding utf8` 阅读解释。第二条只预览资源差异，查看 `preview.json`，文件齐全时应为 `unchanged`。演练使用独立练习副本验证教师提供的测试，真实上课时请在副本中完成指定练习，再运行测试。

```powershell
.\laborbit.exe explain pc01-check.json compile_error > advice.json
.\laborbit.exe repair $task $bundle pc-01 workspace > preview.json
.\laborbit.exe event inbox/session.json twice s01 A01 start > s01-start.json
$active = @(Get-Content workspace/current.json -Raw | ConvertFrom-Json)[-1]
Copy-Item "workspace/$active/resources" practice -Recurse
Push-Location practice
moon test
Pop-Location
```

- `@(...)[-1]` 保证只有一个已安装版本时也能取到完整目录名。请只在 `practice` 内做题。已有练习目录时保留原稿，另选新目录。
- 需要恢复时，先备份作业，仔细看预览中的受管文件名。取消就停在预览。仅在同意覆盖这些文件和运行可信示例后，执行 ` .\laborbit.exe repair $task $bundle pc-01 workspace --confirm`。复检失败会尝试回滚，遇到中断或备份冲突时停止操作，请教师协助。
- 不用 AI 也能完成课程。若自愿启用，请先了解服务地址和数据范围，检查脱敏预览后再决定是否授权。切勿提交源码、个人信息或密钥。

## 3. 交回结果

确认指定练习测试通过并完成后，再生成以下两个事件。未通过时只交已有的真实结果，不能提前标成完成。

```powershell
.\laborbit.exe event inbox/session.json twice s01 A01 verified > s01-verified.json
.\laborbit.exe event inbox/session.json twice s01 A01 complete > s01-complete.json
Copy-Item pc01-claim.json,pc01-check.json,s01-start.json,s01-verified.json,s01-complete.json ../returns/
Set-Location ../../..
```

最后两行适用于同机演练。实际学生机请将这五个文件通过教师指定的独立回传区或离线介质交回。课程作业按教师另行指定的方式提交，勿上传整个工作目录。需要退出试用时停止回传并告知教师匿名编号。确认个人作业已另存后，再清理自己的试用副本。
