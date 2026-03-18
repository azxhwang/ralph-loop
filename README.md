# Ralph Loop Kit

这不是一篇介绍 Ralph Loop 的文章，而是一套可复制到任意 Git 仓库中的最小自动化实现。

目标是把下面这件事跑通：

```text
输入：需求文档 + 额外要求
输出：在目标 Git 仓库里自动循环开发，直到通过验收或达到最大轮次
```

## 1. 设计原则

只保留真正能落地的部分：

1. 单循环，不做多智能体编排
2. 每轮 fresh context
3. 磁盘状态是唯一记忆
4. Worker 和 Reviewer 分离
5. 必须有自动验收脚本
6. 必须有最大迭代次数

核心流程：

```text
task.md + owner-requirements.md
  -> Worker 单轮执行
  -> verifier 验收
  -> Reviewer 单轮审查
  -> SHIP 则退出
  -> REVISE 则写回反馈并进入下一轮
```

## 2. 目录结构

把这个目录复制到目标仓库，例如：

```text
your-repo/
  .ralph-loop/
    run.sh
    verify-git-changes.sh
    bootstrap.sh
    templates/
      AGENTS.md
      review-contract.md
      task-template.md
```

运行后会在目标仓库里创建：

```text
your-repo/.ralph/
  task.md
  owner-requirements.md
  plan.md
  progress.md
  work-summary.txt
  review-feedback.txt
  review-result.txt
  work-complete.txt
  verification.txt
  iteration.txt
  baseline-status.txt
  prompts/
  logs/
```

## 3. 你必须补齐的东西

如果下面这些前提不完整，loop 不能算“真正自动化跑通”。

### 必需项

1. `codex` 或 `claude` CLI 已安装
2. CLI 已登录，且允许非交互执行
3. 目标仓库有明确的“完成定义”
4. 目标仓库有可脚本化的验收命令
5. 目标仓库允许 agent 运行需要的命令

### 最关键的一项：项目专属 verifier

工具包里自带的 `verify-git-changes.sh` 只是最小兜底，只检查：

1. 没有冲突标记
2. 没有空改动
3. 有实际文件变化

但如果你想在真实系统仓库里无人值守跑通，必须补一个项目专属验收脚本，比如：

```bash
#!/usr/bin/env bash
set -euo pipefail

npm test
npm run lint
npm run build
pytest -q
```

或者更严格：

```bash
#!/usr/bin/env bash
set -euo pipefail

pnpm test
pnpm lint
pnpm typecheck
pnpm build
./scripts/e2e-smoke.sh
```

没有这个脚本，Reviewer 只能做“文本意义上的审查”，无法真正决定 `SHIP`。

### 需求文档也必须足够完整

最少要明确：

1. 目标功能是什么
2. 不做什么
3. 验收标准是什么
4. 哪些目录/模块可改
5. 哪些目录/模块不能碰
6. 是否允许联网、安装依赖、迁移数据库、执行部署脚本

## 4. 推荐使用方式

### 方案 A

1. Worker: `codex`
2. Reviewer: `claude`

这是我最推荐的组合，原因是交叉模型审查更稳。

### 方案 B

1. Worker: `claude`
2. Reviewer: `claude`

或者：

1. Worker: `codex`
2. Reviewer: `codex`

只要每轮都是全新进程、全新上下文，也能跑。

## 5. 怎么放进任意仓库

### 方式 1：直接复制

把 `ralph-loop-kit/portable` 里的 `.ralph-loop` 目录复制到目标仓库根目录。

### 方式 2：集中维护

也可以把这个工具包放在单独仓库，通过软链接或同步脚本放到目标工程里。

但真正执行时，建议仍然让 `.ralph-loop/` 位于目标仓库根目录，这样相对路径最稳定。

## 6. 运行方式

最小运行：

```bash
bash .ralph-loop/run.sh \
  --agent codex \
  --reviewer claude \
  --task ./docs/feature-spec.md \
  --requirements "优先保证正确性，不做额外重构，不改公开 API" \
  --verify-command "./.ralph-loop/verify-project.sh" \
  --max-iterations 6
```

如果额外要求很多，建议写成文件：

```bash
bash .ralph-loop/run.sh \
  --agent codex \
  --reviewer claude \
  --task ./docs/feature-spec.md \
  --requirements-file ./docs/owner-requirements.md \
  --verify-command "./.ralph-loop/verify-project.sh" \
  --max-iterations 6
```

## 7. 推荐补充的工程文件

要让 loop 更稳定，建议在目标仓库补这些东西：

1. `AGENTS.md`
   - 给 Codex / Claude Code 写清仓库规则、测试方法、禁改区域
2. `docs/feature-spec.md`
   - 当前需求文档
3. `docs/owner-requirements.md`
   - 风格、边界、优先级、风险偏好
4. `.ralph-loop/verify-project.sh`
   - 项目专属验收脚本
5. `Makefile` 或统一脚本入口
   - 减少不同仓库命令差异

如果目标仓库还没有 `AGENTS.md`，可以直接从下面模板开始：

```text
.ralph-loop/templates/AGENTS.md
```

## 8. 什么情况下它不能算 Ralph Loop 成功

下面这些情况都不算真正跑通：

1. Worker 写完后没有脚本验收
2. Reviewer 只读总结，不检查真实变更
3. 每轮沿用同一会话上下文
4. 没有最大轮次
5. 没有 `SHIP / REVISE` 强制出口
6. 需要中途人工回答问题才能继续

## 9. 参考资料

1. https://ghuntley.com/loop/
2. https://github.com/ghuntley/how-to-ralph-wiggum
3. https://block.github.io/goose/docs/tutorials/ralph-loop/
4. https://github.com/iannuttall/ralph
5. https://docs.anthropic.com/en/docs/claude-code/cli-usage
6. https://docs.anthropic.com/s/claude-code-sdk
7. https://openai.com/index/introducing-codex/
8. https://openai.com/index/codex-now-generally-available/
