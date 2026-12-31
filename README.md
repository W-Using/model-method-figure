# Model Method Figure

把论文方法、公式和模型代码画成可编辑的**英文模型图**。这是独立的 [Agent Skill](https://agentskills.io/specification)，可以画整网、子模块、训练与推理路径。助手负责读懂方法和安排布局；本地脚本按 JSON 图纸生成原生 Visio 图，不会自动把模型代码转换为图纸。

**v1.1.1**　[下载正式版](https://github.com/W-Using/model-method-figure/releases/latest) · [更新记录](CHANGELOG.md) · [反馈问题](https://github.com/W-Using/model-method-figure/issues/new/choose) · [贡献指南](https://github.com/W-Using/model-method-figure/blob/main/CONTRIBUTING.md) · [使用授权](LICENSE)

**本版更新**：无需邀请即可下载和使用。新增三类反馈表单、贡献审核流程和版本一致性检查。绘图效果与 v1.1.0 相同。

没有额外要求时用 **Classic**：Times New Roman、白色分面、立体网络块与连续渐变的分格向量。两路默认蓝黄；三路融合用暖黄、杏橙、柔紫区分分支，蓝色表示相同的池化操作。看清中间量比增加模块数重要。处理定稿时保留原稿样式。只有明确要求换风格时才采用下面的参考流程。

![Scale-specific convolution features, branch weights and a weighted sum](assets/scale-fusion.png)

[可编辑融合图](examples/scale-fusion.vsdx) · [融合图纸](examples/scale-fusion.json)

## 三步开始

1. **获取完整目录**。无需登录或邀请。下载 [v1.1.1 安装包](https://github.com/W-Using/model-method-figure/releases/download/v1.1.1/model-method-figure-v1.1.1.zip) 和 [SHA-256 校验文件](https://github.com/W-Using/model-method-figure/releases/download/v1.1.1/model-method-figure-v1.1.1.zip.sha256)，核对摘要后解压。不要只复制 `SKILL.md`，也不要把版本号留在技能文件夹名上。使用 Git 的用户可改用 `git clone https://github.com/W-Using/model-method-figure.git`。
2. **选择使用范围**。无需安装即可直接指定读取 [SKILL.md](SKILL.md)。需要自动发现时，把解压出的整个 `model-method-figure` 文件夹放入客户端已支持的技能目录。例如，项目级 Claude Code 使用 `.claude/skills/model-method-figure/SKILL.md`；支持 `.agents/skills` 的客户端使用 `.agents/skills/model-method-figure/SKILL.md`。二选一，不嵌套同名目录。重新加载技能或新开会话，请助手说明命中的技能名和版本。未命中就显式给出路径。
3. **给出方法和交付要求**。例如：

> 使用 model-method-figure。根据我给的 forward 和损失函数，画英文总图，另把加权融合展开成子图。训练专用支路单独标明。请给我可编辑源文件、PNG 预览和英文图注。输出到新目录，不动原稿。

没有代码也可以先试：请助手读取 [示例图纸](examples/scale-fusion.json)，解释权重乘回了哪个对象，然后生成试用副本。示例只用于试用，不代表你的算法。

### 环境与首次验证

| 目标 | 需要什么 |
|---|---|
| 让助手制作分组 SVG | 能读写文件、查看渲染图的助手与浏览器；不是 Visio 转换器 |
| 检查图纸和本地资源 | Windows PowerShell 5.1，无需 Visio、Python 或联网 |
| 生成、检查、修改原生 Visio，导出 PNG/PDF | Windows PowerShell 5.1 和已激活的 Windows 桌面版 Microsoft Visio；网页版不能替代 COM |

本包不依赖特定模型、OMP、Tern、私人配置或在线生图服务。脚本只在本机处理文件，使用助手时仍需确认其数据处理权限。

**从 Release 下载时**，在两个附件所在目录打开 Windows PowerShell，解压到一个不存在的新目录。校验失败不要执行包内脚本。

```powershell
$zip = 'model-method-figure-v1.1.1.zip'
$expected = ((Get-Content -LiteralPath "$zip.sha256" -Raw) -split '\s+')[0]
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $expected) { throw 'SHA-256 mismatch' }
if (Test-Path -LiteralPath .\model-method-figure) { throw 'Choose a fresh directory' }
Expand-Archive -LiteralPath $zip -DestinationPath .
```

**从下载目录或 Git 仓库进入技能根目录**，先做不启动 Visio 的检查；已安装桌面 Visio 时可再执行第二条命令。使用 Windows PowerShell 5.1（`powershell.exe`）。若脚本因来源或执行策略被阻止，先核对来源并按组织策略处理，不要关闭系统安全策略。

```powershell
.\scripts\verify.ps1
.\scripts\verify.ps1 -Visio -OutputDirectory ..\figure-trial
```

第一条检查资源、PowerShell 语法、示例和六种模板。第二条要求新的输出目录，生成 `scale-fusion.vsdx`、`scale-fusion.png`、`scale-fusion.pdf`，再把示例页追加到三页样稿的副本 `paper-with-Fig3.vsdx`，核对原页和新页预览。试着在 Visio 中拖动乘号，检查箭头是否跟随。重试时换一个输出目录。要画自己的方法，请把 JSON 复制到项目中，按[操作指南](references/visio.md)修改后再运行 `Draw -Spec`。

## 先看预览，还是直接交付 Visio？

- **先看效果（默认）**：说“先出预览，别动我的文档”。助手用原生候选稿导出 PNG，逐轮修改。确认后直接沿用对应 `.vsdx`，不从截图重新描图。
- **直接交付**：说“直接生成可编辑的 Visio，我自己再改”。助手检查后直接给新文件。
- **放到已有文档**：说“把刚确认的那张加进 `paper.vsdx`，新页叫 `Fig3`”。脚本在独立后台实例里把原生对象追加到**新副本**；原件和已打开窗口保持不变。先保存目标文件中的最新修改。详见 [Append 示例与限制](references/visio.md#把确认页放进另一个文档)。

## 默认就用论文画法

```powershell
.\scripts\visio.ps1 Draw -Spec .\examples\scale-fusion.json -Output .\fusion.vsdx
```

- **ScaleFusion.** Each length-preserving convolution is followed by ReLU. Global average pooling (GAP) reduces each C × L map to a C-dimensional vector. The same linear scorer acts on each vector independently. Softmax normalizes the three scores across scales. Each scalar multiplies its original map, not its pooled vector. Equal-sized labels show the illustrative weights 0.2, 0.5 and 0.3. Color identifies the source branch, not the weight magnitude or the operation. The waveform and feature textures are schematic; crossings without junctions are not merges.

## 通道拆分与重排：机制示例

[三页 ShuffleNet](examples/shuffle.vsdx) · [图纸](examples/shuffle.json)。此例演示怎样把长支路展开、检查通道顺序，不作为其他网络的画风模板。

![Split unit with the lower transformation expanded and channel order shown before and after shuffling](assets/shuffle.png)

```powershell
.\scripts\visio.ps1 Draw -Spec .\examples\shuffle.json -Output .\network.vsdx
.\scripts\visio.ps1 Export -Source .\network.vsdx -Page Split -Dpi 180 -MarginPt 10 -Output .\split.png
```

- **Overview.** [ShuffleNet V2 1.0×](https://github.com/pytorch/vision/blob/4174d08e42fb04453a373a1208bb086913347adf/torchvision/models/shufflenetv2.py) maps a 224 × 224 RGB image to 1000 logits. Each stage begins with a downsampling unit. Repeat counts refer only to subsequent split units.
- **Downsample (D, stage 2, block 1).** Both branches take all 24 input channels. Each stride-two depthwise convolution halves the spatial dimensions. The two rows illustrate distinct 3 × 3 kernels acting independently on two example channels. There is no summation across channels. The lower frame expands the two transformations, not a second pass.
- **Split (S, stage 2, blocks 2–4).** Channels 1–58 pass through unchanged. Only channels 59–116 enter *T*, expanded below. Each branch outputs 58 channels in stage 2, 116 in stage 3 and 232 in stage 4. The circled C concatenates A and B. The two bands show selected channel positions before and after shuffling, not activation values. The spatial axes do not change.

## 明确想用别的画风时

**说明想学哪张图、只借哪些细节。** 有权限使用原稿时，首选原生 `.vsdx`、页名、对应预览；不要上传不相关页面、患者信息或原始样本。只有清晰截图或矢量 PDF 也可以；图形比例能借鉴，但无法由像素还原精确的组合与粘附。只想改配色就保留原图纸和布局。详见 [原生与图片参考流程](references/visio.md)。

> 读取 SKILL.md。方法以我的代码为准。总图参考附件的第二页，只借分区、字体和箭头；子图参考另一张图的矩阵和运算符。先试画一个关键局部给我看，不修改原稿。

**Native**：有原生参考时在授权副页局部改，或用 `Inspect → Sample → Draw -Style` 从选定图元生成样式。**Reference**：只有 PNG/JPEG 时，助手先看图、选取像素坐标和角色，再用 `Sample` 从原尺寸图中取色。字形、线宽和布局需要另判；也可直接用 [配色配置](examples/flat.json)。这些参数不会让一张横图自动变成纵图。

例如，同一网络用 [竖排图纸](examples/upright.json) 配 [彩色圆角](examples/pastel.json) 或 [黑白细线](examples/ink.json)。前者参考 [The Annotated Transformer](https://nlp.seas.harvard.edu/annotated-transformer/) 的分区方式，后者借鉴 [ResNet 图 2](https://openaccess.thecvf.com/content_cvpr_2016/html/He_Deep_Residual_Learning_CVPR_2016_paper.html) 的简单轮廓。计算仍按 ShuffleNet V2。无第三方图片嵌入。竖排示例宽 400 pt，适合以约 89 mm 宽检查，不要把双栏宽度的字号直接套在单栏图上。

```powershell
.\scripts\visio.ps1 Review -Spec .\examples\upright.json -Style .\examples\pastel.json
.\scripts\visio.ps1 Draw -Spec .\examples\upright.json -Style .\examples\pastel.json -Output .\color.vsdx
.\scripts\visio.ps1 Draw -Spec .\examples\upright.json -Style .\examples\ink.json -Output .\mono.vsdx
```

## 分层主干：从网络到一条计算规则

[三页可编辑 Visio](examples/pyramid.vsdx) · [可重绘图纸](examples/pyramid.json) · [Block](assets/block.png) · [GRN](assets/grn.png)

![Four feature stages with variable depth, operation insets and a compact classifier](assets/pyramid.png)

```powershell
.\scripts\visio.ps1 Draw -Spec .\examples\pyramid.json -Output .\model.vsdx
.\scripts\visio.ps1 Export -Source .\model.vsdx -Page Overview -Output .\overview.png -Dpi 180 -MarginPt 8
```

独立绘制的机制示意，计算依据为 Meta Platforms, Inc. and affiliates 的 [ConvNeXt V2 Nano 实现](https://github.com/facebookresearch/ConvNeXt-V2/blob/2553895753323c6fe0b2bf390683f5ea358a42b9/models/convnextv2.py#L120-L122) 与 [GRN](https://github.com/facebookresearch/ConvNeXt-V2/blob/2553895753323c6fe0b2bf390683f5ea358a42b9/models/utils.py#L105-L116)，[原代码许可](https://github.com/facebookresearch/ConvNeXt-V2/blob/2553895753323c6fe0b2bf390683f5ea358a42b9/LICENSE)。图纸不包含原代码、原论文图或真实观测值。

- **Overview.** ConvNeXt V2 Nano processes a 224 × 224 RGB image in four stages. The small plates count residual blocks. Output dimensions follow C × H × W. The lower insets describe the stem and downsampling operations, not additional inputs. The classifier returns logits.
- **Block.** A 7 × 7 depthwise convolution with padding 3 preserves spatial size. Each illustrated input channel has its own 7 × 7 filter and corresponding output channel. The inner computation switches to channels last, expands to 4C, applies GELU and GRN, then projects back to C and restores the original axis order before residual addition. At stage 3, the width changes from 320 to 1280 and back to 320 at 14 × 14.
- **GRN.** Each channel response is a spatial L₂ norm. Dividing by the mean response plus ε gives a gain broadcast across spatial positions. A learned scale and bias, initially zero, modulate this branch before adding the input. The profiles show illustrative channels, each strip scaled to its own maximum. The input scene and feature textures are illustrative.

## 六种独立构图

[打开六页原生 Visio 模板](templates/layouts.vstx) · [查看六页矢量 PDF](assets/layouts.pdf) · [修改图纸与导出](references/visio.md)

![Six model layouts: parallel branches, gated fusion, pretraining, distillation, multi-scale convolution and self-attention](assets/layouts.png)

双击 `.vstx` 创建新绘图，先另存为自己的 `.vsdx`。要直接得到单页，不必手工删页，在技能根目录用 Windows PowerShell 5.1 运行：

```powershell
.\scripts\visio.ps1 Draw -Template DualBranch -Output .\dual.vsdx
.\scripts\visio.ps1 Draw -Template All -Stencil .\assets\method-violet.vssx -Output .\my-layouts.vsdx
```

| 页名与图纸 | 适合的问题 | 要按实际方法核对的地方 |
|---|---|---|
| [DualBranch](templates/dual-branch.json) | 同一输入，两条并行特征路径 | 局部 CNN 与全局 Transformer 分别池化，拼接后接一个二分类头 |
| [Multimodal](templates/multimodal.json) | 图像和时序信号融合 | 两路投影到相同维度，先拼接求门控，再用互补权重逐元素融合 |
| [Pretrain](templates/pretrain.json) | 自监督预训练与监督微调 | 两视图共用编码器和投影头；下游只一次性继承编码器参数 |
| [Distillation](examples/transfer.json) | 教师学生知识蒸馏 | 冻结教师只提供软目标，预测路径不经过教师和训练损失 |
| [MultiScale](templates/multiscale.json) | 展开多尺度卷积子模块 | 卷积核宽 3、5、7，保持序列长度；通道拼接后投影回原通道数，才能残差相加 |
| [AttentionLoss](templates/attention-loss.json) | 展开单头自注意力和分类损失 | 沿键轴归一化权重，作用于值矩阵；按令牌均值池化后分类，真实标签只进入损失 |

这六页是独立示例，不是同一个模型的六个阶段。总图与子图搭配前核对输入输出、符号和维度，不能因为风格相同就认定接口相同。需要改结构时，复制上表链接的 JSON 到项目目录，用 `Draw -Spec` 生成个人版本。不要直接改技能自带文件。准备分享可编辑文件时，建议直接由脚本生成 `.vsdx`；手工从模板新建的绘图可能记录本机模板路径。

## 使用自己的方法与参考图

**有现成方法和母版时**，把相关文件交给助手，例如：

> 读取 `model-method-figure/SKILL.md`。根据我给的最终方法节、模型前向、损失函数和推理配置，画一张英文总框架图，再把两个创新点各画一张子图。总图参考我指定的第一张图，子图保留各自原稿的结构。保留本文数学符号，按双栏通栏宽度检查。先给我英文图注和 PNG 预览，保留可编辑的试验副本，不写入原件。

**没有母版时**，可直接用下面的合成例子试用：

> Read `model-method-figure/SKILL.md`. Draw an editable English overview and a separate detail figure for the masked pooling example in the README. Keep the same symbols and colors across both figures. Show how masking changes the weights and how each weight acts on its original feature vector. Return SVG sources, PNG previews, and English captions in a new output location. Leave the examples unchanged.

以实际置入宽度核对字号。指定期刊和参照优先；没有参照时，本包蓝黄示例的 Times New Roman 普通标签字号约占宽度的 1.83%，不是所有风格的硬性要求。

## Visio 图元库与自动化

**手工绘图**：在桌面版 Visio 的形状窗口选择「更多形状 → 打开模具」，打开 [method.vssx](assets/method.vssx)。拖到绘图页后改实例，不要改母版。[method.vsdx](examples/method.vsdx) 的 `Gallery` 页展示 [24 个基础图元](assets/gallery.png)，`GalleryPlus` 页展示 24 个组合图元，`GalleryOps` 展示 [21 个数据与算子图元](assets/gallery-ops.png)，包括可逐格编辑下标和颜色的通道带。`Overview`、`Pooling` 是下方同一算法的原生示例。

![Native Visio masters for tensors, neural networks, and feature selection](assets/gallery-plus.png)

组合图元按行排列：特征表示、卷积与池化、注意力与残差、训练与蒸馏、概率与门控、筛选与融合。图中的数值和分支只为讲解机制，不是实验结果。优先核对自己的算法再选图元。

**用脚本生成**：在本目录打开 Windows PowerShell 5.1，使用已有的桌面 Visio。无需 Python 或下载依赖。脚本只创建新文件，目录须已存在。示例文件已提供，不必先运行 `Build`。

```powershell
.\scripts\visio.ps1 Draw -Spec .\examples\method.json -Output .\trial.vsdx -Gallery
.\scripts\visio.ps1 List -Source .\trial.vsdx
.\scripts\visio.ps1 Export -Source .\trial.vsdx -Page Overview -Output .\preview.png -Dpi 180
```

[命令、图元参数、粘附端口和副页修改](references/visio.md) · [示例 JSON](examples/method.json)。源图只读，脚本没有写回原件的开关。不要把含私人资料的原文件、副本或形状清单打包分享。

### 换配色，画英文师生分支

三套模具都能直接打开，每套都含有相同的 69 个图元。保持特征、强调色和辅助线的含义一致。切换模具不会给已经放置的形状重新上色。自定义 `-Style` 与指定 `-Stencil` 二选一。

| 模具 | 主色与强调色 | 用法 |
|---|---|---|
| [Classic](assets/method.vssx) | 浅蓝与暖黄 | 默认，与原始蓝黄图元一致 |
| [Sage](assets/method-sage.vssx) | 青绿与杏橙 | 下方蒸馏示例 |
| [Violet](assets/method-violet.vssx) | 淡紫与湖蓝 | 相同图纸的另一套配色 |

```powershell
.\scripts\visio.ps1 Draw -Stencil .\assets\method-sage.vssx -Spec .\examples\transfer.json -Output .\transfer.vsdx
.\scripts\visio.ps1 Export -Source .\transfer.vsdx -Page Distillation -Output .\transfer.png -Dpi 180
```

[打开可编辑的蒸馏图](examples/transfer.vsdx) · [查看生成图纸](examples/transfer.json)。冻结教师、梯度阻断、学生预测与训练损失可分开移动。预览使用 `Sage` 配色。

![Teacher and student paths with a training-only KL loss](assets/transfer.png)

**Knowledge distillation.** A frozen teacher produces soft targets *q*. A trainable student produces class probabilities *p*. Training minimizes KL(*q* ‖ *p*); inference takes the most probable student class. Patches and feature values are illustrative.

## 英文示例：同一模块的两种尺度

这组原创示例不对应真实实验。总图只交代 `H, m` 如何进入池化、`z` 如何参与预测；子图展开权重计算。不能把训练标签画成推理输入。

![Shared window encoder, validity mask and prediction head](examples/overview.svg)

**Figure 1. Model overview.** A shared encoder extracts a feature vector from each signal window. Masked pooling combines the feature vectors into a representation used for binary prediction. Only the training loss requires a target label. The signals and feature values are illustrative.

![Masked pooling with one excluded window](examples/pooling.svg)

**Figure 2. Masked pooling.** A shared projection scores each window. Invalid scores are set to negative infinity before the softmax over windows. The resulting weights scale the original feature vectors, not the scores. The third window contributes nothing despite having the largest raw score.

### 怎样判断子图画对了

- 输入 `H` 的三行依次是 `h₁ = (2, 1, 0, 1)`、`h₂ = (0, 1, 3, 1)`、`h₃ = (4, 0, 2, 0)`，有效标记 `m = (1, 1, 0)`。例子限定至少一个有效窗口；全无效时原方法必须另行定义行为。
- 令 `w = (ln(2)/2, 0, 0, 0)`，则 `sᵢ = wᵀhᵢ` 给出 `ln 2, 0, ln 4`。先屏蔽第三项，再对窗口归一化，权重为 `2/3, 1/3, 0`。如果先归一化再简单置零，前两项就会错误地变成 `2/7, 1/7`。
- 输出 `z = Σᵢ αᵢhᵢ = (4/3, 1, 1, 1)`。收起子图后，外部仍只有 `H, m` 两个输入和 `z` 一个输出。两张图都不需要、也不应出现性能指标。

## 本地验收与限制

在 Windows PowerShell 5.1 与桌面版 Visio 中运行上述命令。验收时用模板新建绘图，核对页名、英文文字和连接。重开示例中的三个图库页，检查母版与标签一一对应。另存副页后检查原页和源文件未变，逐页检查实际导出。见 [实际用法与安全边界](references/visio.md)。

自动化按配置放置图形，不自动推断模型，也不自动避障。PNG 按图形外接范围裁切，与 PDF 的纸张留白可能不同。跨机使用需在目标电脑核对字体及打印设置；未验证网页版 Visio 或其他操作系统。

## 更新、回退与反馈

- 查看[版本变化](CHANGELOG.md)，先把自己改过的图纸和输出移到个人项目中。把旧技能目录整体备份到技能搜索路径之外，再放入新版，重新加载后运行校验。不要合并两版目录。需要回退时先保护当前文件，再换回完整旧目录并复验。卸载时只移出该技能目录，不用改系统设置。
- 找不到技能：核对文件夹名及 `SKILL.md` 层级。没有 Visio：使用助手制作 SVG，不能把 SVG 改后缀当原生稿。提示输出已存在：换新名称。图形重叠：用 `Review` 初筛，再查看真实渲染并修改图纸；结构检查不能替代目视验收。
- [报告 Bug、反馈绘图效果或建议功能](https://github.com/W-Using/model-method-figure/issues/new/choose)。请用内置示例或合成数据复现，不要上传未发表论文、真实样本、私有路径或凭据。操作细节见[构图规范](references/design.md)和[原生操作指南](references/visio.md)。
- 想改代码、图元或说明？[Fork 项目](https://github.com/W-Using/model-method-figure/fork)，在自己的新分支提交修改后向 `main` 发起 [Pull Request](https://github.com/W-Using/model-method-figure/compare)。无需申请写权限。测试、绘图对比和作者署名见[贡献指南](https://github.com/W-Using/model-method-figure/blob/main/CONTRIBUTING.md)。
- 你可以免费使用本技能并发表自己生成的图。请分享官方链接，不要另行分发技能包。旧版 ZIP 中的邀请说明已过时，公开发布包的授权见[当前许可](https://github.com/W-Using/model-method-figure/blob/main/LICENSE)。
