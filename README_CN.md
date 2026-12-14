# LunaRein

[English](README.md)

[MoonTown 研究数据导入器](adapters/moontown/README.md) 核对已审查的实验凭据，提取供新策略独立采样的问题。

**LunaRein** 是基于 MoonBit 原生构建的语言模型强化学习控制平面，名称由 `Luna` 和 `Rein` 组合而成。

它沿用了 SLIME 验证过的核心数据流（采样生成、行为 logprob 记录、奖励计算、优势估计、训练更新以及策略权重同步），并围绕清晰的归属划分和带版本约束的契约重新设计。

~~~text
环境 / 提示词来源
          |
          v
采样运行时 --------> 不可变轨迹 --------> 奖励与评分服务
 (LunaFlux)              |                        |
                         +-----------+------------+
                                     v
                                 优势构造
                                     |
                                     v
                                训练运行时
                                     |
                                     v
                              下一代策略权重
~~~

## 产品边界

LunaRein 负责的范围：

- 精确的策略代际血缘追踪
- 采样组管理以及不可变的 token 对齐轨迹证据
- 严格区分模型 logprob 和实际采样 logprob 语义
- 关联拼接奖励、参考分以及优势值
- 确定性的轮次状态机和更新状态机
- 检查点发布协议的所有权管理
- 面向采样、评分、奖励及训练运行时的强类型协议

LunaRein 不负责的范围：

- 模型推理服务、KV 显存管理、token 调度及算子内核（归属 LunaFlux）
- 集群节点编排、生命周期管理及租户策略（归属 LunaNexa）
- 通用 Agent 框架、沙箱平台或应用层运行时
- 任意 Python 钩子、后端参数透传或运行时动态代码加载

## 已落地的 v1 核心模块

当前原生控制平面库包含以下模块：

- `contracts/identity`、`contracts/trajectory`、`contracts/reward`、`contracts/experiment`、`contracts/update`：定义精确血缘标识和不可变证据结构
- `protocols/rollout`：约束有界 N 槽位采样生成及 teacher-forced 评分协议
- `algorithms/advantage`：计算 REINFORCE、参考 KL、GRPO 及 GAE/PPO 训练目标
- `protocols/trainer` 和 `protocols/publication`：定义优化器步进证据和失败即关闭的发布状态模型
- `adapters/publication_fs`：逐字节校验 safetensors 权重，按原子化无覆盖方式落盘，并支持基于精确摘要的重启恢复
- `orchestrator/round` 和 `orchestrator/cycle`：驱动绑定单一策略代际的多组采样到权重提交状态机
- `orchestrator/pipeline`：串行化已提交的策略血缘，控制背压，并在管线内通过带类型的重要性修正约束有界陈旧回放

端到端测试已跑通完整的内存协议流转。LunaFlux 和选定的训练运行时只需遵循这些协议，无需在源码层面依赖 LunaRein。

仓库还附带一个可选的 [LunaGrad 适配器](integrations/lunagrad/README.mbt.md)，用于演练带掩码的单步策略更新以及跨进程重启的文件系统发布流程。它属于独立模块，核心库不依赖它。

本仓库目前尚未宣称达到完整物理集群生产就绪状态。经过数值校验的 LunaFlux 适配器、选定训练器适配器、传输层认证、在途编排恢复、运维命令以及长周期物理训练验证，均列在实施计划的发布门槛中。

## 架构与目录布局

核心契约包不引入后端、网络、文件系统、训练、推理或集群依赖。外部运行时通过适配器转换为核心契约类型：

~~~text
contracts/identity
  ├─ contracts/trajectory ── contracts/reward ── algorithms/advantage
  ├─ contracts/experiment
  └─ contracts/update

protocols/{rollout,trainer,publication}
                 │
                 v
orchestrator/round ── orchestrator/cycle ── orchestrator/pipeline
                 │
adapters/* ---> 外部运行时（LunaFlux / 训练器 / 环境 / LunaNexa）
~~~

- 轨迹、奖励、参考评分、优势值、训练引用和更新证据各自独立，避免单一可变 `Sample` 对象堆砌异构状态。
- 非初始策略代际必须记录父代精确摘要。版本不匹配、策略过期、缺失 logprob、评分拼接不全或权重更新含糊时，系统直接拒绝并失败关闭。

## 快速开始与验证

在仓库根目录执行以下命令，可更新接口、格式化代码、运行原生警告零容忍检查、执行测试并校验依赖边界：

~~~sh
moon info
moon fmt
moon check --target native --deny-warn --warn-list +73
moon test --target native --deny-warn --warn-list +73
scripts/validate-boundaries.sh
~~~

此前在 MoonBit v0.10.15（2026-11-20）环境下，原生警告零容忍检查（启用警告 73）、全部 99 项原生测试及依赖与技术债边界脚本均全部通过，未屏蔽任何警告或测试用例。

## 相关文档

- [产品契约](docs/PRODUCT_CONTRACT.md)
- [系统架构](docs/ARCHITECTURE.md)
- [实施计划](docs/PLAN.md)
- [技术债治理策略](docs/DEBT_POLICY.md)
- [SLIME 参考说明](docs/SLIME_REFERENCE.md)
- [LunaGrad 适配器说明](integrations/lunagrad/README.mbt.md)
