# 参与 Model Method Figure

本指南说明怎样反馈问题、验证绘图改动并向 `W-Using/model-method-figure` 提交贡献。无需主仓库写权限。

## 先选入口

| 想做什么 | 入口 | 最有帮助的材料 |
|---|---|---|
| 命令报错、导出失败 | [报告 Bug](https://github.com/W-Using/model-method-figure/issues/new?template=bug.yml) | 环境、最少步骤、实际报错 |
| 箭头连错、模型含义不对、图面难读 | [反馈绘图效果](https://github.com/W-Using/model-method-figure/issues/new?template=figure.yml) | 页名、对象、预期计算和脱敏局部图 |
| 新增图元、模板、工作流 | [建议功能](https://github.com/W-Using/model-method-figure/issues/new?template=feature.yml) | 当前做不到的事和可判断的验收标准 |

先搜索[已有问题](https://github.com/W-Using/model-method-figure/issues)。大改先讨论，错字和小修复可以直接提 PR。Issue、Fork、日志和上传的附件可能对所有人可见。请只用内置示例或合成输入，删去用户名、路径、凭据、未公开论文和真实样本。不要公开粘贴敏感材料来证明问题。

## 第一次提交

1. 登录 GitHub，点击 [Fork](https://github.com/W-Using/model-method-figure/fork) 在自己的账号下创建副本。只改文档也可使用 GitHub 网页编辑，在自己的分支提交。
2. 本地开发时，在 Windows PowerShell 中执行以下命令。把 `YOUR-LOGIN` 换成自己的 GitHub 用户名，分支名按问题命名。

```powershell
git clone https://github.com/YOUR-LOGIN/model-method-figure.git
cd model-method-figure
git remote add upstream https://github.com/W-Using/model-method-figure.git
git fetch upstream
git switch -c fix/arrow-spacing upstream/main
```

3. 一次只处理一个问题。先改图纸或脚本，再更新受影响的图稿与说明。不要直接覆盖唯一的原稿。图内用英文，计算关系优先于画风。PowerShell 脚本兼容 5.1，含中文时保留 UTF-8 BOM。
4. 完成下方验证后，只暂存本次相关文件，用 `git diff --cached` 检查内容，提交并推送到自己的 Fork。首次推送可用 `git push -u origin HEAD`。
5. 点 [Compare across forks](https://github.com/W-Using/model-method-figure/compare)，选 `base: W-Using/model-method-figure:main`，`head` 选自己的分支。按模板说明原因、验证和未验证项。收到修改意见时继续向同一分支提交，无需新建 PR。

## 怎样验收

在技能根目录运行 `./scripts/verify.ps1`。这一步不需要 Visio，会解析 PowerShell 脚本、核对资源链接并检查内置图纸和样式。增加图纸或样式时把相应 `Review` 用例加入该脚本。布局提示仍需人看，结构通过不等于图画对了。

涉及实际绘图时，用 Windows PowerShell 5.1 和桌面版 Visio 运行：

```powershell
.\scripts\verify.ps1 -Visio -OutputDirectory ..\figure-trial
```

输出目录必须是新路径。还应按 [Visio 指南](references/visio.md) 重绘改动直接影响的页面。对照同宽、同 DPI 的前后预览，逐条核对分支、维度、箭头、标注和裁切；重开源文件，改字和移动图元，检查粘附。改动母版要核对配套模具、图库和用到它的示例。不具备 Visio 时请明确写“未验证”和需要维护者复核的页面，不要用截图代替原生验证。

## 审核和署名

- `Skill validation` 在 GitHub 托管的 Windows 环境中运行官方 `skills-ref` 和本项目的离线验证，不启动 Visio。外部贡献者首次运行工作流可能需要维护者批准。准许运行检查不等于同意合并。
- 贡献者的 PR 由 [@W-Using](https://github.com/W-Using) 审核。推送新的代码改动后需重新审核。维护者自己的 PR 也要通过检查，但 GitHub 不允许自己批准自己的 PR。不要直接推送 `main`。
- 用关联 GitHub 的提交邮箱或 GitHub 提供的 `noreply` 地址。合并时保留作者信息；多人共同完成且压缩提交时，使用 [Co-authored-by](https://docs.github.com/en/pull-requests/committing-changes-to-your-project/creating-and-editing-commits/creating-a-commit-with-multiple-authors) 记录真实作者。合并后可查看[贡献者统计](https://github.com/W-Using/model-method-figure/graphs/contributors)。署名不授予仓库写权限。
- 提交前阅读 [使用许可](LICENSE)。只提交自己有权提供的材料；对第三方方法补足出处，不复制无权分发的图稿和素材。

## 正式发布清单（维护者）

合并代码不等于发布。每次获准正式发布都要递增版本；文档、许可或分发修正也要更新补丁号。普通贡献 PR 无需自行发版。

1. 从最新 `main` 建立发布分支。以 `SKILL.md` 的 `metadata.version` 为准，同步 README 顶部、下载链接和示例 ZIP 名，在 `CHANGELOG.md` 顶部写明日期、变化及升级影响。运行 `scripts/verify.ps1` 后提交 PR。
2. 检查通过并合并后，根据合并提交创建同名版本标签 `vX.Y.Z`。用 `git archive --format=zip --prefix=model-method-figure/` 从该提交打包，生成 `model-method-figure-vX.Y.Z.zip` 和同名 `.zip.sha256`。不要改写旧标签或替换历史附件。
3. 解压到新目录，运行 `skills-ref validate` 和 `scripts/verify.ps1 -Visio`，检查原生图、重开及导出。发布中文 GitHub Release，上传这两个附件并设为 Latest。
4. 核对 `main`、标签和 Release 提交，匿名回下载附件，核对摘要、安装包内容和主页链接。只有上述检查通过后才对用户宣布发布完成。
