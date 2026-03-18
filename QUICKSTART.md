# Ralph Loop Quickstart

这份文档只回答一个问题：

**如何在一个新的 Git 仓库里启动并使用自动化 Ralph Loop。**

如果你只想尽快跑起来，先看这篇；如果你想理解完整设计，再看 [README.md](/Users/vincent/Code/my-blog/ralph-loop-kit/README.md)。

## 1. 先确认这个仓库适不适合

自动化 Ralph Loop 适合这样的仓库：

1. 有明确需求文档
2. 有可以脚本化的验收方式
3. 允许 AI agent 在仓库里读文件、改文件、跑命令

如果你的任务必须频繁人工拍板，或者没有任何自动验收命令，这套 loop 只能“跑起来”，很难“真正收敛”。

## 2. 前置条件

在目标仓库机器上至少要满足这些条件：

1. 安装了 `git`
2. 安装了 `codex` 或 `claude`
3. 对应 CLI 已登录
4. CLI 支持非交互执行
5. 仓库依赖已经安装好
6. 测试、lint、build 之类的命令本地能单独跑通

先自己手动验证一次：

```bash
codex exec --help
claude --help
git status
```

如果这里都跑不通，不要先启动 Ralph Loop。

## 3. 把工具包放进目标仓库

有两种方式。

### 方式 A：直接复制

把这个目录复制到目标仓库根目录：

```text
.ralph-loop/
```

也就是把 [portable/.ralph-loop](/Users/vincent/Code/my-blog/ralph-loop-kit/portable/.ralph-loop) 整个复制过去。

### 方式 B：用 bootstrap 安装

在当前仓库执行：

```bash
bash ralph-loop-kit/portable/.ralph-loop/bootstrap.sh /path/to/target-repo
```

它会把以下文件装到目标仓库：

1. `.ralph-loop/run.sh`
2. `.ralph-loop/verify-git-changes.sh`
3. `.ralph-loop/verify-project.sh`
4. `.ralph-loop/templates/review-contract.md`
5. `.ralph-loop/templates/task-template.md`
6. `.ralph-loop/templates/AGENTS.md`
7. `AGENTS.md`，如果目标仓库原本没有这个文件

## 4. 在目标仓库里补齐必须文件

安装完工具包后，不要急着跑。先补这几样。

### 4.1 需求文档

建议放一个需求文档，例如：

```text
docs/feature-spec.md
```

最少要写清：

1. 要做什么
2. 不做什么
3. 验收标准
4. 哪些目录能改
5. 哪些目录不能改

可以直接从模板开始写：

```text
.ralph-loop/templates/task-template.md
```

### 4.2 Owner Requirements

如果你对风格、边界、优先级有额外要求，单独写一个文件，例如：

```text
docs/owner-requirements.md
```

建议写清：

1. 优先正确性还是优先速度
2. 是否允许重构
3. 是否允许改公共接口
4. 是否允许加依赖
5. 是否允许联网
6. 是否允许数据库迁移、部署脚本等高风险动作

### 4.3 项目专属 verifier

这是最重要的一步。

安装脚本生成的 `.ralph-loop/verify-project.sh` 只是占位文件，默认只会调用基础检查。你必须把它改成项目自己的验收脚本。

例如前端项目：

```bash
#!/usr/bin/env bash
set -euo pipefail

bash ./.ralph-loop/verify-git-changes.sh
pnpm lint
pnpm typecheck
pnpm test
pnpm build
```

例如 Python 服务：

```bash
#!/usr/bin/env bash
set -euo pipefail

bash ./.ralph-loop/verify-git-changes.sh
ruff check .
pytest -q
```

没有这一步，Reviewer 没法可靠地给出 `SHIP`。

## 5. 推荐再补一个 AGENTS.md

如果目标仓库没有 `AGENTS.md`，建议补一个。

它至少要说明：

1. 仓库结构
2. 如何运行测试
3. 哪些目录可以改
4. 哪些目录禁止修改
5. 是否允许安装依赖
6. 是否允许联网或执行危险命令

这样 Worker 和 Reviewer 在新上下文下仍然有稳定规则可读。

如果你不想从空白开始写，可以直接基于下面模板修改：

```text
.ralph-loop/templates/AGENTS.md
```

## 6. 第一次启动 Ralph Loop

进入目标仓库根目录后，执行：

```bash
bash .ralph-loop/run.sh \
  --agent codex \
  --reviewer claude \
  --task ./docs/feature-spec.md \
  --requirements-file ./docs/owner-requirements.md \
  --verify-command "./.ralph-loop/verify-project.sh" \
  --max-iterations 6
```

如果你没有单独的 owner requirements 文件，也可以直接写成命令行参数：

```bash
bash .ralph-loop/run.sh \
  --agent codex \
  --reviewer claude \
  --task ./docs/feature-spec.md \
  --requirements "优先正确性，不允许改公开 API，不允许额外重构" \
  --verify-command "./.ralph-loop/verify-project.sh" \
  --max-iterations 6
```

## 7. 启动后内部发生了什么

启动后，脚本会自动做这些事情：

1. 创建 `.ralph/` 状态目录
2. 拷贝需求文档和 owner requirements
3. 记录 loop 开始时的 git 状态基线
4. 拉起 Worker 做一轮修改
5. 执行 verifier
6. 拉起 Reviewer 做一轮审查
7. 如果 Reviewer 输出 `SHIP` 且 verifier 通过，则停止
8. 否则写回反馈，继续下一轮

你不需要中途回答问题。真正的“记忆”都在 `.ralph/` 文件里，不在 agent 会话里。

## 8. 怎么看运行结果

运行过程中和结束后，重点看这些文件：

1. `.ralph/progress.md`
   记录每轮开始时间和迭代过程
2. `.ralph/work-summary.txt`
   Worker 本轮做了什么
3. `.ralph/review-feedback.txt`
   Reviewer 要下一轮修什么
4. `.ralph/review-result.txt`
   当前轮结论，`SHIP` 或 `REVISE`
5. `.ralph/verification.txt`
   最近一次验证输出
6. `.ralph/logs/`
   每轮 agent 原始日志
7. `.ralph/prompts/`
   每轮喂给 agent 的 prompt

如果最终 stdout 打印的是 `SHIP`，说明这次 loop 成功收敛。

## 9. 常见失败原因

### 失败原因 1：verifier 太弱

表现：

1. agent 改了一些文件
2. Reviewer 也给了 `SHIP`
3. 但真实功能其实没完成

原因：

你的 `verify-project.sh` 只做了最小 git 检查，没有覆盖真实功能。

### 失败原因 2：需求文档太空

表现：

1. agent 不断改方向
2. Reviewer 每轮反馈都很抽象
3. 很难收敛

原因：

spec 没写清边界、验收标准和禁改范围。

### 失败原因 3：仓库规则不透明

表现：

1. agent 顺手改了不该改的东西
2. 改动触发了额外破坏
3. Reviewer 多轮都在纠偏

原因：

没有 `AGENTS.md` 或类似工程规则文档。

### 失败原因 4：命令本地本来就跑不通

表现：

1. verifier 总失败
2. Worker 不断尝试修环境
3. loop 卡在基础设施问题

原因：

仓库本身就没达到可开发状态，比如依赖没装、测试本来就红。

## 10. 推荐的首次实践方式

第一次不要选大任务，建议选这种：

1. 一个明确 bug 修复
2. 一个有现成测试的功能补全
3. 一个范围小的重构

不要第一次就选：

1. 整体架构改造
2. 跨多个服务的大需求
3. 需要大量联网调研的任务
4. 需要数据库迁移和部署联动的任务

## 11. 最小成功标准

如果一次运行满足下面几点，就可以认为你在新仓库里把自动化 Ralph Loop 跑通了：

1. Worker 和 Reviewer 都是非交互执行
2. 每轮都是 fresh context
3. 有项目专属 verifier
4. Reviewer 基于真实仓库状态做 `SHIP / REVISE`
5. 整个过程中不需要人工回答问题
6. 最终输出 `SHIP`，并且仓库验证命令仍然通过

## 12. 一条推荐命令

如果你已经把需求文档、owner requirements 和 verifier 都准备好了，通常直接跑这条：

```bash
bash .ralph-loop/run.sh \
  --agent codex \
  --reviewer claude \
  --task ./docs/feature-spec.md \
  --requirements-file ./docs/owner-requirements.md \
  --verify-command "./.ralph-loop/verify-project.sh" \
  --max-iterations 6
```

这就是当前这套自动化 Ralph Loop 的标准启动方式。
