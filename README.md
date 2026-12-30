# 小鼠步态与前肢运动学分析

本仓库将实验用 R Notebook 整理为可独立运行的函数，**不含真实数据**。步态仪和姿态追踪是两条独立流程，源代码未证明两者属于同一批动物，不能按文件顺序自动配对。

| 原笔记主题 | 整理后的调用 | 输入 → 输出 |
| --- | --- | --- |
| 步态检测仪批量提取 | `extract_gait()` | 各 Excel 首张工作表 → 步态指标汇总 |
| 脊髓损伤小鼠关节角度 | `analyse_dlc()`、`plot_pose()` | DeepLabCut CSV → 逐帧角度及活动范围、可选轨迹检查 |
| 提取 R 写入的数据 | `merge_angles()` | 同一分析单元的角度表 → 纵向拼接前三列 |

原“科研绘图”仅是 RStudio 自带的 `plot(cars)` 示例，未收录。原始笔记留在本地；此处是整理版，不是逐字存档。

## 快速开始

在仓库根目录执行 `Rscript --vanilla tests/smoke.R`。仅基础 R 即可检查合成坐标和步态表；安装 **readxl**、**openxlsx** 后还会验证 Excel 读写。使用 UTF-8 环境（Windows 建议 R 4.2 或更高）。不自动安装包。

以下示例需自行设置环境变量，分别指向**仓库外**的输入目录及新的输出目录。示例名称不代表真实样本。已有输出不会被覆盖。

```r
source("R/batch.R", encoding = "UTF-8")
src <- Sys.getenv("MOUSE_INPUT")
out <- Sys.getenv("MOUSE_OUTPUT")
stopifnot(dir.exists(src), nzchar(out), !dir.exists(out))

# A. 步态仪：仅放原始步态导出表，不放汇总文件
runs <- list.files(file.path(src, "gait"), pattern = "[.]xlsx?$",
                   ignore.case = TRUE, full.names = TRUE)
extract_gait(runs, file.path(out, "gait.xlsx"))

# B. 姿态：与 A 独立，可单独执行
clips <- file.path(src, "pose", c("clip_a.csv", "clip_b.csv"))
plot_pose(read_dlc(clips[1]))
for (f in clips) analyse_dlc(f, file.path(out, "angles"))

# 仅在两段确属同一分析单元且需要拼接时运行，合并后不保留帧号与来源
merge_angles(file.path(out, "angles", c("clip_a.xlsx", "clip_b.xlsx")),
             file.path(out, "combined.xlsx"))
```

## 分析口径与注意事项

- 步态仪：首行作为字段名，取**第 4 个数据行**，列名和单位见 `R/analysis.R` 的 `gait_fields`。请先核对 Paw 与 Statistics 所代表的爪位和统计量。原单文件示例可用 `fields = c("GMSF", "AM")`。批处理按传入顺序排列，替代原稿逆序累加及无效工作表名。
- DLC：前三行是模型、关键点、坐标标题。首列为帧号，随后严格按**手、腕、肘、肩**四组 x/y/likelihood 排列，使用前四组，程序只校验坐标列结构，不自动推断解剖名称。y 取反。任一点置信度低于 0.95 或坐标缺失则剔除该帧；不插值。轨迹图默认显示前 12 个有效帧。
- 肩角相对垂直线，以肘在肩右侧为正。原稿左向水平分支双重取负得到 +90°，保留这一特殊行为，正式分析前请核实。肘角用余弦定理，腕角取内角的补角、按原斜率关系定号。退化关节或斜率不定导致无效值时停止汇总，不擅自补零。
- 每关节的 max/min 是 ≥95% 分位及 ≤5% 分位的**尾部均值**（含边界值），extent 为二者之差，单位为度。不是单帧极值或分位数差。
- 整理时改用数值置信度、修复无低置信帧时的空索引，限制反余弦的浮点边界，末列附原帧号。合并时只接收前三列名为 shoulder、elbow、wrist 的角度表，区分真正的 CSV 和 Excel；不将原始 DLC 表当成角度表。

合成测试不能替代原始样本复核。正式使用前需检查列序、关键点方向、帧筛选和历史结果。
