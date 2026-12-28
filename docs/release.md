# LabOrbit v0.1.0 发布清单

## 候选内容

- 仓库为 [lllg123/LabOrbit](https://github.com/lllg123/LabOrbit)，分支为 main。确认模块名 `lllg123/laborbit`、版本 `0.1.0`、[Apache-2.0 正文](../LICENSE) 和 [更新记录](../CHANGELOG.md)。
- [根包接口](../pkg.generated.mbti)覆盖 Inventory、CourseTemplate、Snapshot、Session、Bundle、Delivery 和 ClassReport 等数据与计算。原生 CLI 负责本机采集、读写、运行示例和导出。安装 CLI 与演示请按 [README](../README.md) 使用仓库源码。
- 查阅 [C19 回归矩阵](regression.md) 和 [试用边界](pilot-results.md)。遇到覆盖作业、误报就绪或未经确认外发时停止发布。

## 在干净目录复验

从候选提交用 `git archive --format=zip HEAD -o ../LabOrbit-source.zip` 导出并解压到空目录。使用 `moon 0.1.20261104`、`moonc 0.10.20+65efd5b93` 和原生 C 编译器。先在源码根目录执行以下命令。

```sh
moon update
moon fmt --check
moon check --target native --deny-warn
moon test --target native --deny-warn
moon build --target native --deny-warn
moon info
moon run cmd/laborbit -- --help
moon run examples/classroom -- local/six-seats
```

检查所有生成的 mbti 与归档一致，核对 [CI](https://github.com/lllg123/LabOrbit/actions/workflows/ci.yml) 对应提交的结果。当前应有 61 项测试通过。打开 local/six-seats/classroom.html，与 classroom.csv 对照。预期 5/6 回报、就绪 2/6 → 3/6、开始 3/5、完成 2/5，A04 缺件恢复且练习保留。

## 发布前核对

1. 从同一提交另取干净副本，排除 local、构建缓存、凭据和课堂数据。运行 `moon publish --dry-run` 检查打包及注册表权限，确认登录账号有权发布目标模块。
2. 在所有检查通过后，核对 main 的提交哈希与候选一致，检查远程没有同名标签，再用 `git tag -a v0.1.0 <已核验提交> -m "LabOrbit v0.1.0"` 准备附注标签。
3. 正式发布需单独执行。推送标签、创建 GitHub Release 和发布 Mooncakes 包后分别验证可访问性，成功后再补充日期与链接。
