# Visio：从认可的图到新方法

用途：在 Windows 桌面版 Visio 中复用英文图元、制作独立候选稿，避免覆盖参考页、误连箭头或破坏数学文字。

## 默认画法：先把数据流画清楚

正常起稿不传 `-Style`，也不要求用户先找参考图。按 [三路加权融合](../assets/scale-fusion.png) 的视觉语言起稿。新图以事实为准：一个输入分叉，不把内部表示重复画成输入；同一个变量在分支、加权及合并处沿用同色与同下标。用户只要求对照方法、没有要求换风格时，不照搬对方画法。

- [分支示例](../examples/scale-fusion.json)：`branchA` 蓝、`branchB` 黄、`apricot` 杏橙、`branchC` 紫。两路用蓝黄；三路用黄、杏橙、紫，蓝色标识共同操作。适用于立体块、特征条、系数条、示意 `Feature`、分格 `Label` 和连接线。圆形计算符号保持白底深色轮廓，即使旧图纸指定分支色也不随之着色。提供实值 `values` 时不要再指定 `role`。灰度下用位置和下标区分。`-Style` 下杏橙角色改用主色与强调色的中间色。
- 默认 `Draw` 在带分支色的楔形块和 `LayerBlock` 内用短矢量轮廓做投影；文字对准正面，不对文字加阴影。组内 `Relief` 是衬底，不是额外网络层。整体移动或缩放时选组，改文字时选组文字，改面色时选相应分面。印刷稿不要直接给文字组套模糊阴影，导出后检查 PDF 是否含位图。
- `-Stencil` 只换母版，不会改写分支角色的固定色。用 `-Style` 的 `primary`、`accent` 指定 `branchA`、`branchB`，用 `auxiliary` 指定 `branchC` 线色并派生浅色图元；没有第三个色样时保留柔紫。取样时检查三路颜色能否区分。
- [通道示例](../examples/shuffle.json) 展开较长的变换，用同名符号标清它在主图中的位置。只有完整输入同时进入两路时才用 `junction` 给 `Concat` 画无文字分叉点，指向它的 `Forward` 可用 `stem` 去掉箭头。沿通道拆分时标明两段索引。逐通道卷积可指定分支 `role`，同色系的不同格阵表示不同卷积核，不代表具体权值。
- [通道带](../assets/shuffle.png) 的 `ChannelBand` 是一个原生组。`channels` 从左到右写八个示意格，每格如 `{"role":"branchA","text":"*a*_{1}"}`。色义限 `branchA`、`branchB`、`branchC`、`apricot`；省略格写 `…` 并保持来源颜色。`fontPt` 设置各格字号。两条带的顺序须按实际置换填写，脚本不推断算法。每格代表通道而非池化值，实际通道数与空间尺寸另标。普通 `Label` 的 `neutral` 是中性省略格，`Frame` 的 `anchor` 只隐藏框线，不会把小格编组。
- 用 `faceRatio` 独立控制 `WideVolume` 或 `SlimVolume` 的特征面宽高比。明确写 `width,height`；正面宽度为 `height × 48/58 × faceRatio`，必须小于总宽。比如正方形输入用 `1`，扩大总宽只会增加深度。使用随附模具，改组高后仍须留下正的叠层深度。
- `Depthwise` 用两条独立路径示意逐通道卷积：`X₁ → K₁ → Y₁`、`X₂ → K₂ → Y₂`，不是只有两个通道。`kernelSize` 为 1–11 的整数，两个独立方核按同一尺寸分格；格数不是步幅。其他尺寸或非方核省略该字段并另标实际尺寸。示例按通道倍率 1 绘制，倍率不为 1 或需要跨通道混合时要按实际关系另画。旧版单核模具请换用包内新版再重绘。普通 `Conv1D` 在层内写一次核宽即可，不要在块外加悬空格子。

## 把确认页放进另一个文档

先保存桌面 Visio 中的编辑。操作可信的本地 `.vsdx`，脚本不会读取当前窗口中未保存的内容。`-Source` 是原生候选稿，`-Page` 是被选中的那一页；`-Destination` 是要保留原页的文档，`-NewPage` 是新增英文页名；`-Output` 必须是第三个、尚不存在的 `.vsdx` 路径。

**预览阶段**：以下例子在技能目录运行，把输出写到外部新目录。已有候选稿可跳过 `Draw`，从 `List` 确认页名。把这次的候选路径、页名和摘要保留到确认阶段；换稿要重新给用户看。用户明确要求直接交付时不需要额外等一轮确认。

```powershell
$tool = '.\scripts\visio.ps1'
$work = '..\figure-review'
New-Item -ItemType Directory -Path $work -ErrorAction Stop | Out-Null
$candidate = Join-Path $work 'draft-01.vsdx'
& $tool Draw -Spec .\examples\scale-fusion.json -Output $candidate
$approvedHash = (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash
& $tool Export -Source $candidate -Page ScaleFusion -Dpi 180 -MarginPt 10 -Output "$work\draft-01.png"
```

**确认目标后**：用示例三页文件模拟用户指定的文档。实际使用时替换 `$paper`，先确认页清单与版本。`-SourceSha256` 和 `-DestinationSha256` 可以校验先前记录的版本；不要临时重算候选摘要冒充先前认可的摘要。省略时只保护本次命令执行期间的版本。

```powershell
$paper = '.\examples\shuffle.vsdx'
$paperHash = (Get-FileHash -LiteralPath $paper -Algorithm SHA256).Hash
& $tool List -Source $paper
$copy = Join-Path $work 'paper-with-Fig3.vsdx'
& $tool Append -Source $candidate -Page ScaleFusion -Destination $paper -NewPage Fig3 `
    -SourceSha256 $approvedHash -DestinationSha256 $paperHash -Output $copy
& $tool List -Source $copy
& $tool Export -Source $copy -Page Fig3 -Dpi 180 -MarginPt 10 -Output "$work\Fig3.png"
& $tool Export -Source $copy -Page Fig3 -Output "$work\Fig3.pdf"
```

`Append` 只移入选中的一页，不另画图，也不使用系统剪贴板。输出保留目标的其他页面，包括可能包含私密信息的原页。只支持独立、非空的原生前景绘图；有背景页依赖、图片、OLE 对象或辅助线时拒绝。只选没有跨页引用、外部数据或链接依赖的候选页；不迁移源文档的审阅历史。目标可含背景页，新页放在前景页末尾。页名与已有显示名或内部名冲突时换新名，不自动改名或替换。复制同一文档内的页面请用 `Revise`。

脚本在独立实例中只读打开输入，把所有原生形状作为一个选择集移入新页；先另存、重开临时稿，检查页清单、图元数、胶合关系、页面尺寸和 180 dpi 的渲染结果。遇到内容偏移、主题变化导致预览不一致或输入已变化时不提交输出。即使通过也要目检目标版式和打印结果。遇到占用或无权限时不要关闭用户窗口，保留候选再处理。

## 参考图操作：先选你要保留的东西

**有 Visio**：请给能合法使用的 `.vsdx`、页名及这页的 PNG/PDF。能提供脱敏的单页副本就不需要整本论文。相同方法微调优先 `Revise`，副页能保留原有组合、箭头和位置；不同模型不要整页挪用，先识别可复用的形状、内部细节和间距，再按新接口重组。用户自制图元可在 Visio 中从授权的副本拖到新图，检查组内文字和链接后重新粘附。保留原稿独立归档，不把私有图元写入通用模具。

```powershell
$tool = '.\scripts\visio.ps1'
& $tool List -Source .\reference.vsdx
& $tool Inspect -Source .\reference.vsdx -Page Overview -Output .\reference-page.json
& $tool Export -Source .\reference.vsdx -Page Overview -Output .\reference-page.png -Dpi 180
```

查看 `Content`、`WidthPt/HeightPt`、`NativeLeaves`、`ForeignObjects` 和 `Shapes`。`ForeignOnly` 表示只有外来对象（如单张图片）；`Mixed` 要逐区检查。不要把一个图片外的原生标题当成整页可拆。`Native` 也可能是文字转曲的碎片，不保证标签可编辑。按 `GroupPath` 找真正的图元和文字，检查 `FontPt`、`Char.Font`、`FillForegnd/FillBkgnd`、`FillPattern`、`LineWeightPt`、箭头和粘附。样式表达式如 `THEMEGUARD(...)` 不等于屏幕 RGB，必须对照导出。用代表性标签的字号除以参考页有效成图宽度，再乘目标宽度；不要取标题和上下标的均值。组内对象的相对间距与层叠关系也要取样。

**按图元 ID 采样**：从这一次的 `Inspect` 清单选两个实际着色的面、一个正文字框和一条主箭头。下例 ID 仅示意，不能跨文件套用。主色和强调色必选；`label` 取首个字符样式的字族、字号、文字色，`wire` 取线宽，`auxiliary` 可另指定辅助线颜色来源。`flat` 是对基础网络块的造型选择，不从颜色猜测。若参考和目标画布宽度不同，使用前按有效成图宽度调整 `bodyPt`。

```powershell
@{primary=6;accent=21;label=1;wire=82;flat=$true} | ConvertTo-Json | Out-File .\roles.json -Encoding utf8 -NoClobber
& $tool Sample -Source .\reference-page.json -Spec .\roles.json -Output .\my-style.json
& $tool Draw -Spec .\examples\pyramid.json -Style .\my-style.json -Output .\styled.vsdx
```

`Sample` 只读清单，输出可复用的样式数值，不把参考文字、路径或几何带入新稿。渐变只取 `FillForegnd` 的显式 RGB，不复制全部渐变；主题公式、缺失字体、外来对象应换取样对象或转入人工对照，不静默套用默认色。需要原图形状时仍应在授权的原生副本上修改。

带 `text` 的节点按 `fontPt × bodyPt / 16` 排字，两个值缺省均为 16。复用本来就写了 `fontPt:14.5` 的图纸时，要保留 14.5 pt 应设 `bodyPt:16`，不要把采样得到的 14.5 再缩放一次。

需要更多角色时，给映射添加 `"roles":{"Stage":12,"Point":18,"Flow":29}`。每个编号选独立原生形状或组内叶子，取得填色、轮廓、线宽、文字颜色及圆角。`"turn":29` 单独选择箭头，读取转弯半径和箭头尺寸。使用新版 `Inspect` 输出；不要从不同页拼 ID。采样保留数值，不复制虚线、箭头语义、渐变方向或原文。

**只有图像或 PDF**：取原尺寸、未裁边的清晰图。先定哪个区域是视觉中心、什么在同一行、哪些是反馈，按相对位置和宽高重新排版。取大面积纯色内部，避开白边、阴影和文字抗锯齿。文字、梯度和箭头只能近似，优先用可选中文字的矢量文件。先用一个局部比较形状、密度、间距和接点；不要把参考图作为整页背景再描字。没有可用参照时再选内置构图。

**从截图本地取色**：先在原尺寸 PNG/JPEG 里选色块中心。坐标从左上角 `(0,0)` 按原像素计数，不是聊天界面或缩略图的坐标。下面的点来自公开参考图示意，换图必须换点。脚本只读取图像；输出不包含原图、路径、文字或其他元数据。

```powershell
@{primary=@(219,155);accent=@(218,233);fills=@{Entry=@(84,460);Stage=@(308,124)}} |
    ConvertTo-Json -Depth 4 | Out-File .\points.json -Encoding utf8 -NoClobber
& $tool Sample -Source .\reference.png -Spec .\points.json -Output .\sampled.json
```

`primary` 与 `accent` 必选，可加 `ink` 和 `auxiliary`。`fills` 映射到 `roles.<名称>.fill`。取周围 3 × 3（边界内）的各 RGB 通道中位数，半透明按白底合成；全透明、越界或非整数坐标拒绝。颜色只是起点，不自动识别字体、边框或流程。只有 JPEG 压缩色时，以视觉对照确认。需要留边框就明确补 `stroke`，需要平面网络块就设 `flat:true`。

**将测量结果用于新图**：按角色填写自己的 JSON，可从 [平面示例](../examples/flat.json) 起步。必填 `primary` 和 `accent`；可选 `ink`、`auxiliary`（颜色均为 `#RRGGBB`）、`font`（本机字体族名）、`bodyPt`（相对基准 16 等比调整文字）、`linePt`（主连接线宽）、`flat`（关闭常规渐变并将楔形网络和线性叠片改成平面框）。`flat` 不会把空间张量和机制图标变成矩形；全平面参考要同时选择二维对象和对应构图。字号改变后必须另核字框。配置不能包含源页路径、形状公式或未声明字段。

```powershell
& $tool Review -Spec .\examples\pyramid.json
& $tool Draw -Template DualBranch -Style .\examples\flat.json -Output .\alternative.vsdx
& $tool Export -Source .\alternative.vsdx -Page DualBranch -Dpi 180 -MarginPt 8 -Output .\alternative.png
```

`-Style` 用本次配置在内存中构建所需母版，不会覆盖现有模具；不能同时用 `-Stencil`。它不自动读图、迁移参考文件或重排布局。适配不同风格时仍需单独修改图纸。只需沿用原图且有可编辑源页时，不必先丢弃原有版式再做风格配置。

### 角色与轮廓

[竖向图纸](../examples/upright.json) 配合 [彩色圆角样式](../examples/pastel.json) 或 [黑白细线](../examples/ink.json)。`turnPt` 为连线转角半径（0–72 pt），`arrowSize` 为 Visio 箭头尺寸档（整数 0–6）；不会把连接改成无方向线。页面按宽高自动选择打印方向。`roles` 的键是自定义英文角色名，首字符为字母，可用字母、数字、连字符或下划线，最多 48 个字符，不能占用默认内置角色。示例：

```json
{"primary":"#C3E8F6","accent":"#FFE3C0","flat":true,"turnPt":10,"arrowSize":1,
 "roles":{"Stage":{"fill":"#F2F2F3","stroke":"#000000","linePt":2.15,"radiusPt":13},
          "Flow":{"stroke":"#123463","linePt":1.4}}}
```

在图纸对象上写 `"role":"Stage"`，连线上写 `"role":"Flow"`。有角色的图纸必须把配套样式同时交给 `Review` 和 `Draw`。角色独立控制 `fill`、`stroke`、`ink`、`linePt`（0.1–10 pt）和 `radiusPt`（0–144 pt）。不填 `fill` 即透明，不填 `stroke` 即无边框；边线角色必须有 `stroke`。自定义角色支持 `Frame`、`Label`、圆形算子，以及 `flat:true` 下的网络块、叠片，不覆盖复杂张量内部的固有结构。作为底板的 `Frame` 先放，不能遮住要保留的图元。颜色不能用任意 ShapeSheet 公式。

## 脚本入口

从技能根目录运行 Windows PowerShell 5.1。`scripts/visio.ps1` 自动加载同目录的辅助脚本。请保留 UTF-8 BOM。只处理可信的本地文件，不要更改系统执行策略。所有输出都必须是不存在的新文件，输出目录要先创建。`Revise` 的第二个例子需要先准备修订清单。

```powershell
$tool = '.\scripts\visio.ps1'
$src = '.\examples\method.vsdx'
& $tool List -Source $src
& $tool Inspect -Source $src -Page Overview -Output .\shapes.json
& $tool Revise -Source $src -Page Overview -NewPage Candidate -Output .\copy.vsdx
& $tool Revise -Source $src -Page Overview -NewPage Edited -Spec .\edits.json -Output .\edited.vsdx -Verbose
& $tool Export -Source $src -Page Pooling -Output .\pooling.png -Dpi 600
& $tool Export -Source $src -Page Pooling -Output .\pooling.pdf
& $tool Build -Output .\custom.vssx
& $tool Draw -Stencil .\custom.vssx -Spec .\examples\method.json -Gallery -Output .\rebuilt.vsdx
```

- `List` 列出页名和顶层图形数；`Inspect` 递归导出子形状、组路径、文本、页面坐标边界（英寸）、基础样式与粘附关系。清单可能包含原文，不外发。
- `Revise` 只读打开源文件，在内存中新建副页，另存为**完整文档副本**，成功后才输出。没有 `-Spec` 时只复制页。副本包含其他所有原页，不是脱敏文件。源文件、原页和已有输出都不覆盖。
- `Export` 按页导出单页 PNG 或 PDF。PNG 默认 600 dpi，可用 72–1200；初看建议 180。PDF 使用 Visio 打印版面，不按图片像素裁切，排版检查时核对方向和白边。
- `Build` 从空白页重建 69 个母版。`-Palette` 仅用于 `Build`，取 `Classic`（默认蓝黄）、`Sage`（青绿与杏橙）或 `Violet`（淡紫与湖蓝）。例如 `& $tool Build -Palette Violet -Output .\violet.vssx`。也可以直接选择 [现成模具](../README.md)，作为 `Draw -Stencil` 的输入或在 Visio 中拖放。形状窗格的小图标是简化标记，实际配色看画布。
- `Draw` 自动提示潜在构图问题，不自动避障或改稿。`-Gallery` 在正文后按实际模具增加 `Gallery`、`GalleryPlus`、`GalleryOps`。旧模具只生成自己包含的索引；缺少所需母版时报错。
- `Review -Spec` 或 `Review -Template` 只检查结构，不打开 Visio。它提示明确尺寸的非文字节点贴边、同一条主线上相似轮廓表达不同运算、同向图里大段无绕行的反向主路。阈值是排查线索，非审美打分。它不能检查实际字宽、参考相似度、图片裁边或模型正确性。渲染后仍需目验。`Export -MarginPt 8` 仅供 PNG，按 DPI 向上取整添加白边，默认 0，不改变图元。

### 从构图模板开始

从 [六页模板](../templates/layouts.vstx) 新建一份副本，或使用 `Draw -Template`。内置名称分别为 `DualBranch`、`Multimodal`、`Pretrain`、`Distillation`、`MultiScale`、`AttentionLoss`。`All` 按此顺序创建全部六页。`Draw` 只接受 `-Template` 和 `-Spec` 中的一个，`.vstx` 用于新建模板，`.vsdx` 用于日常编辑、盘点、修订和导出。

```powershell
$tool = '.\scripts\visio.ps1'
& $tool Draw -Template All -Output .\paper.vstx
& $tool Draw -Template Distillation -Stencil .\assets\method-sage.vssx -Output .\teacher.vsdx
& $tool Export -Source .\teacher.vsdx -Page Distillation -Output .\teacher.pdf
[IO.File]::Copy((Resolve-Path .\templates\multiscale.json).Path, (Join-Path $PWD 'my-block.json'), $false)
& $tool Draw -Spec .\my-block.json -Output .\my-block.vsdx
```

`-Template` 从技能目录读取内置图纸；`-Spec` 读取用户指定的 JSON。自定义图纸先复制到一个未占用的新路径，修改后再生成。`Distillation` 复用 [蒸馏示例](../examples/transfer.json)，没有第二份配置。`-Gallery` 只在要求时额外生成图元页。

**分享前检查**：`.vstx` 是供 Visio 新建绘图的模板，不是 `Inspect` 或 `Export` 的输入。手工从模板新建后，即使移除作者信息，生成的 `.vsdx` 也可能在 `docProps/app.xml` 的 `Template` 字段里保存本机文件路径。要分享通用示例，直接运行 `Draw -Template All -Output .\share.vsdx`，并检查文档属性、嵌入文件和外部链接。已经手工改过的版本不要用重绘结果覆盖；检查副本，或只分享核验过的 PDF。

**怎样改模板而不改错方法**

1. 在 [图纸清单](../README.md) 选一张与数据流一致的图。先记下每路输入、融合算子、输出和只在训练使用的量。旧图不能证明这些关系成立。
2. 只改字时保留节点 `id`；改模块时同步调整所有相关边的 `from`、`to` 和端口。增加分支后，检查汇合变量的维度与次序。改为直接相加时去掉不再需要的拼接或投影，不要只换算子图标。
3. 图例中 `C` 表示拼接，圆形 `σ` 为 Sigmoid。多模态图里的乘法是逐元素乘法，注意力图里的乘法是矩阵乘法。`Pretrain` 的 CE 以 logits 为输入（包括对数归一化）；`AttentionLoss` 里的 CE 接收概率。不要重复加 softmax。图中示意块的格数不代表真实维度。
4. 复查目标版宽。内置画布宽 864 pt；常规标签 16 pt，置入 17.8 cm 宽版面时约为 9.3 pt。若标签不够大，优先减少同一页的模块、拆图或增加版宽。没有指定版面时只报告检查宽度，不能据此声称符合某学校或期刊。

### 画新图

[完整示例](../examples/method.json) 为 UTF-8 JSON。`pages` 数组每页含 `name, width, height, nodes, edges`；节点用唯一英文 `id`、`master` 和中心 `x,y`。**坐标和尺寸是 pt，原点在左上，向右、向下为正。** 默认使用母版尺寸，`width,height` 可单独调整。正文 16 pt 对应示例 864 pt 页宽。数字标签通过 `fontPt` 局部调整。`text` 用 `\n` 换行、`*w*` 斜体、`_{i}` 下标、`^{T}` 上标；不要嵌套。只允许英文和数学符号，不解析任意命令或 LaTeX。

| 母版 | 表达方式与可调内容 |
|---|---|
| `Signal`, `Maps`, `Tokens`, `Matrix` | 合成波形、卷积特征面、令牌交互、示意矩阵。用于讲机制，并非实验数据 |
| `Encoder`, `Fusion`, `Projection` | 蓝色编码块、黄色模块、投影块；用 `text` 改标签 |
| `Feature`, `Mask` | 四格特征和三格掩码；`values` 分别接受四项或三个 0/1，特征格色深只示意类别 |
| `FeatureMap`, `Ribbon` | 多行特征面与六格单行向量；`Label` 单独标名。二者可用 `"role":"fused"` 表示真正融合后的结果，不能用 `values`。组内白线可独立编辑，在组的 ShapeSheet 改 `FillBkgnd` 和 `FillForegnd` 即可同步各面，不逐格填色 |
| `ChannelBand` | 八格有序通道带。逐格提供 `channels`，不要指定整组 `text`、`role` 或 `values`。每格有独立文字、下标和颜色，连线粘到整组 |
| `LayerBlock`, `Coefficient` | 短层块及标量条；`text` 写英文操作或数值。同组标量用相同的 `width`、`height` 和等间距，权重大小用数值表示，颜色只区分来源 |
| `Weight`, `Probability` | `level` 为 0 到 1 的填充比例，后者带刻度 |
| `LinearHead`, `Softmax`, `Loss` | 平面叠片，展示短操作与损失 |
| `Sum`, `Multiply`, `Add`, `Concat`, `Sigmoid` | 圆形算子，预置 Σ、×、+、C、σ |
| `Frame`, `Label` | 虚线分组、独立英文标签。框不是内部节点的自动容器 |
| `Forward`, `Auxiliary`, `Transfer` | 黑色前向、青色辅助、虚线迁移；在 `edges` 的 `style` 中使用 |

每条边例如 `{"from":"enc:R:0.25","to":"h1:L","style":"Forward"}`。端口为 `节点:边:比例`，边选 `L/R/T/B`，左右边比例从上到下、上下边从左到右，缺省居中。两端粘附到图元。`viaY` 指定水平绕行线距页顶的 pt，适合底部跳连；`viaX` 指定垂直绕行线距页左的 pt，适合上下分流。两者不可同时指定；均省略时直接相连。移动后复查路径，脚本不自动避障。按实际方法重排、增删图元和连接，不是只替换示例标签。

### 组合图元：什么时候可以整组使用

[英文扩展图库](../assets/gallery-plus.png) 按下表排列。新图纸直接放置组合，例如 `{"id":"skip","master":"Residual","x":320,"y":130}`。尺寸和坐标单位与基础图元相同。组合已包含可编辑子形状，不能用节点级 `text` 或 `fontPt` 在上面叠一整块文字；外部标题另放 `Label`，内部改字用 `Inspect` 与 `Revise` 定位子形状。必要时用原生 Visio 在副本上改。

| 母版 | 含义与使用边界 |
|---|---|
| `Tensor`, `Vector`, `ChannelStack`, `PatchGrid` | 多层立体网格、分格渐变向量、通道带、局部放大。格数仅为示意，若代表真实维度须按来源修改 |
| `MultiScaleConv`, `DilatedConv`, `MaxPool`, `AvgPool` | 并行卷积核、间隔采样、同一 2 × 2 输入窗口的最大值和均值。示例 2、6、8、4 对应 8 与 5 |
| `Transformer`, `MultiHead`, `Attention`, `Residual` | 两个残差子层、三头拼接、未缩放点积注意力、恒等跳连。`Attention` 左侧 Q/K/V 端口依次为 `L:0.125`、`L`、`L:0.875`。归一化层、缩放因子、投影、因果掩码均不能凭空推断 |
| `TeacherStudent`, `Frozen`, `Trainable`, `StopGradient` | 两分支汇入蒸馏损失、雪花冻结、火焰可训练、前向恒等但阻断反向。训练状态并不等同于梯度路径；有单独的部署输出时用 [展开图纸](../examples/transfer.json) |
| `Distribution`, `Threshold`, `SigmoidGate`, `MaskMatrix` | 类别概率、阈值判别、Sigmoid 逐元素门控、有效与无效位置。示例概率合计 1，阈值相等归入保留侧 |
| `Filter`, `Conflict`, `Arbitration`, `WeightedSum` | 按掩码保留特征、标签不一致、按置信度取较大者、两路加权求和。示例仲裁未定义平局，不能直接代替采用低熵优先等规则的算法 |

组合表示一组内部关系，外部连线粘到组的边界。内部线条使用随组缩放的二维路径；它们不负责跟踪单独拖动的子形状。缩放后检查字号、框内换行和箭头。要将外部线粘到任一内部算子、重排内部支路或逐项修改掩码时，改成独立节点和连接，核对每个出口。多个颜色主题不可改变算法或标签。

### 数据和算子图元

见 [图元预览](../assets/gallery-ops.png) 和 [分层图纸](../examples/pyramid.json)。这些组合用独立 `Label` 标注；仅需强调层级的标题可在有 `text` 的节点设 `"bold":true`。不要在所有对象上同时放长标题、细节和公式。

| 组合 | 使用限制 |
|---|---|
| `ImagePlane`, `SlimVolume`, `WideVolume`, `LayerPlate` | 合成图像、薄/厚特征叠层、重复层片。面大小表示空间变化时，单独标注通道和单位；用片数计数时必须与实际层数一致 |
| `PatchConv`, `StrideConv`, `SpatialPool`, `SpatialNorm` | 分别是非重叠 4 × 4、2 × 2 窗，空间平均与 L₂ 归约，不能拿来指代别的核、池化或归约轴 |
| `BlueProfile`, `GoldProfile` | `values` 接受六个 0–1 数字，按列控制高度，不自动归一化；颜色随主题改变。原量、分母、显示尺度与是否示意写清楚。不是性能图 |
| `Depthwise`, `LayerNorm`, `Gelu`, `AxisOrder` | 逐通道窗口、沿通道中心化/标准化示意、GELU 函数、三条轴的首轴移到末尾。逆置换不能直接用相同方向的线序 |
| `ExpandChannels`, `ReduceChannels` | 两种投影方向。格数示意宽度变化，实际倍率用标签说明 |

### 修改既有页

以下是为示例生成 `edits.json` 的方式，先执行上面的 `Inspect`。使用**源页**清单中的 `Id`，不要记住上次的编号。

```powershell
$inv = Get-Content -Raw -Encoding UTF8 .\shapes.json | ConvertFrom-Json
$item = @($inv.Shapes | Where-Object NameU -eq 'enc')
if ($item.Count -ne 1) { throw 'Expected one encoder' }
@{ edits = @(@{ id = $item[0].Id; old = 'Shared'; new = 'Tied'; fontPt = 16 }) } |
    ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 .\edits.json
```

同一 ID 的改动写在一项内。`old/new` 对应唯一、区分大小写的字面片段，不使用上面的标记语法。`fontPt` 按该形状最大字符行字号等比例调整各行，不作用于整组子形状。`dx,dy` 采用 Visio 页面**英寸**，右、上为正，只移动顶层非一维且自身没有出向粘附的图形。未知 ID、歧义文本、同名页都应先纠正，不绕过校验。修改原有中英混排页后仍须逐项检查英文和数学排版。

## 先辨认源页

1. 区分只读参考文件、待追加的目标文件、独立试验副本。记录目标文件的版本或校验值。不要为获得一张参考页就用参考文件覆盖目标。检查文件是否有未保存编辑；遇到锁定，先用已确认的磁盘版做独立预览，不声称看到了未保存内容。
2. 用 Visio 列出页名和缩略图，分别找总图与子图。按内容和用户确认的版本辨认，不把最后一页、同名旧页或页码当作定稿。中英文页并存时使用英文页；只有中文页就复制后逐项翻译。
3. 在同一页上同时检查导出图和形状清单。按组递归记录 `Page / Group path / Shape ID / NameU / Type / OneD / Bounds / Text / Style source`，另记连接线两端及粘附关系。大图看质感，清单找对象。若整页只有一张图片，只能参考外观，不能据此承诺原生可编辑。
4. 为每类对象选一个真实图元：网络块、特征条、注意力权重、平面算子、主箭头、辅助线和数学标签。检查填充、渐变角度与端点、描边、箭头大小、字族和字符样式。源清单不含样式时查 ShapeSheet，不能只凭截图猜颜色。

## 在独立副本上重组

- 手工操作先复制文件到新的工作路径，确认副本与源一致。脚本采用只读打开、内存复制页、另存新文件的方式，不获取原件写锁。跨文档优先复制所需选择集。页面同名时使用新名称或停下协调，不能先删除同名页。保存原页面尺寸和坐标系。不要把无关旧页、外部链接或数据带到分享版。
- 先把参考页原样导出一次作为基准。分三步改：换输入与关键模块；放中间特征、算子和分支；接线、换英文、调版面。每一步都重新导出 PNG 并查看。旧方法只作样式来源，逐个移除副页里已失效的语义元素。
- 组内结构完整时保留组合。仅在确需编辑子形状时进入组；若必须解组，限制在副页最外层。复制、解组、重组后重新获取 ID；用组路径、名称、文字和几何位置核对映射。同一个 ID 在另一个页面可能代表完全不同的对象。
- **已有公式只改字符片段**：用 `Characters.Begin` 与 `Characters.End` 指定替换范围，从后往前改；不要整体重写 `Shape.Text` 抹掉字符样式。新建标签要分别设置变量、下标、上标和算子。按真实字宽调框，不用连续空格模拟上下标。校对 `p`、`p̂`、`p̃` 和 `pᵢ`，不能互换。
- 用页面坐标取得边界；嵌套形状可用 `BoundingBox(0x2001, …)`，写回子形状时换算为父组坐标。核对单位和定位点，不能把 PNG 像素直接当内部英寸。局部移动后重新量取，不能沿用旧的框坐标。
- 已粘附的连接线保留或重建连接点，避免覆盖粘附公式。自由线段才直接调 `BeginX / BeginY / EndX / EndY`。复用同角色线的 `EndArrow`、`EndArrowSize`、`LineWeight`、`LineColor` 等样式，检查左右端是否反了。圆圈从实际轮廓接入，不指向圆心、外框或标签。

## 使用自动化时

- 只处理可信文件。脚本使用独立 `Visio.InvisibleApp` 实例，不附着用户进程。已有文件均以只读、禁宏、禁自动数据刷新模式打开。不要替用户确认安全提示。只将成功产出的候选稿另存为新文件；异常时放弃未完成编辑，在 `finally` 关闭自己的文档并退出自己的实例。
- Windows PowerShell 5.1 遇到参数化 COM 属性时可用 `InvokeMember` 的 `GetProperty` 访问 `CellsU`、`CharPropsRow` 等。函数名用 `Verb-Noun`，避开 `cp`、`rm`、`sc` 等别名。对象定位失败、同名页、坐标单位不符均应中止，不按序号猜测。
- 记录实际变更的页名、对象、修改前后和原因。不要直接重放旧项目脚本或依赖固定 ID。导出时若为裁边临时组合，使用另一个只读打开的副本，禁止把临时组合保存回候选稿。

## 交付前的两次检查

**预览检查**：先输出可读预览，逐点看箭头尖、断线、公式、外边界及灰度区分。检查图例及嵌入图片也为英文。需要高分辨率位图时可按 600 dpi 导出，核实实际像素和置入宽度，不能只看设置是否成功。矢量 PDF 从真正的矢量源导出。提交预览时同时保留生成它的候选文件，标明正式文件未改。

**写入检查**：收到明确的文件、页和版本许可后，重新核对目标未变且已关闭；备份并验证能打开。只追加许可的新页，保留其他页。重新打开目标文件，核对旧页、新页、页名、公式与可编辑性；从正式页再导出一次，与批准预览比对。若来源在等待中变化，先合并到最新副本并重新预览。未经单独许可不清理过程页、不替换论文图片。
