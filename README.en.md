# Mouse Gait and Forelimb Kinematics

[简体中文](README.md) | **English**

This repository turns experimental R notebooks into standalone functions. **It contains no experimental data.** Gait analysis and pose tracking are independent workflows. The original code does not establish whether the same mice were studied in both, so do not pair files by position.

## Analysis workflows

Choose a workflow based on your input files. See [R/batch.R](R/batch.R) for batch processing and file handling, [R/analysis.R](R/analysis.R) for formulas and field names, or jump to the [worked example](#quick-start).

```mermaid
flowchart TD
    A["Gait system Excel exports"] --> B["extract_gait · Read the first sheet<br/>of each workbook"]
    B --> C["gait_row · Check fields and row count"]
    C --> D["Verify Paw and Statistics<br/>Extract the fourth data row"]
    D --> E["Combine one row per file<br/>in input order"]
    E --> F[("Gait summary<br/>gait.xlsx")]

    G["DeepLabCut CSV files"] --> H["read_dlc · Verify hand, wrist, elbow, shoulder order<br/>Keep valid frames with all four likelihoods ≥ 0.95<br/>Reverse the y-axis"]
    H -.-> Q["Optional: plot_pose<br/>Inspect trajectories and orientation"]
    H --> I["joint_angles · Compute shoulder, elbow<br/>and wrist angles for each frame"]
    I --> J["angle_index · Compute both tail means<br/>Range of motion = upper mean − lower mean"]
    J --> K[("Framewise angles and original frame IDs<br/>id.xlsx")]
    J --> L[("Nine metrics across three joints<br/>id_index.xlsx")]
    K -.-> M["Optional: merge_angles<br/>Stack the three angle columns only<br/>for clips from the same unit of analysis"]
```

**Choosing an output:** Inspect individual frames in `id.xlsx`. To compare joint ranges of motion, use the `*_extent` columns in `id_index.xlsx`. Here, `id` is the input filename without its extension. Dashed arrows indicate optional steps. In the pose workflow, `analyse_dlc()` computes all summary metrics before writing either workbook. If any angle is invalid, it stops before writing.

### Notebook to function reference

| Original notebook topic | Functions | Input → output |
| --- | --- | --- |
| Batch extraction of gait measures | `extract_gait()` | First sheet of each workbook → gait summary |
| Joint angles in mice with spinal cord injury | `analyse_dlc()`, `plot_pose()` | DeepLabCut CSV → framewise angles and ranges of motion, with optional visual checks |
| Combining tables exported from R | `merge_angles()` | Angle tables for one unit of analysis → first three columns stacked by row |

The original plotting notebook contained only RStudio’s default `plot(cars)` example and is not included. The original notebooks remain local. This repository contains refactored code, not a verbatim archive.

## Quick start

Run `Rscript --vanilla tests/smoke.R` from the repository root. Base R suffices for checks with synthetic coordinates and gait tables. If **readxl** and **openxlsx** are installed, the test also checks Excel input and output. Use a UTF-8 environment (R 4.2 or later recommended on Windows). The scripts do not install packages automatically.

Set `MOUSE_INPUT` to an existing input directory and `MOUSE_OUTPUT` to a new output directory, both **outside the repository**. The filenames below are placeholders. The scripts will not overwrite existing outputs.

```r
source("R/batch.R", encoding = "UTF-8")
src <- Sys.getenv("MOUSE_INPUT")
out <- Sys.getenv("MOUSE_OUTPUT")
stopifnot(dir.exists(src), nzchar(out), !dir.exists(out))

# A. Gait: keep only original gait exports in this folder, not summary files.
runs <- list.files(file.path(src, "gait"), pattern = "[.]xlsx?$",
                   ignore.case = TRUE, full.names = TRUE)
extract_gait(runs, file.path(out, "gait.xlsx"))

# B. Pose: independent of A and can be run on its own.
clips <- file.path(src, "pose", c("clip_a.csv", "clip_b.csv"))
plot_pose(read_dlc(clips[1]))
for (f in clips) analyse_dlc(f, file.path(out, "angles"))

# Merge only if both clips belong to the same unit of analysis and pooling is intended.
# The combined table retains neither frame IDs nor source filenames.
merge_angles(file.path(out, "angles", c("clip_a.xlsx", "clip_b.xlsx")),
             file.path(out, "combined.xlsx"))
```

## Analysis conventions and checks

- **Gait exports:** The first row contains field names. The script extracts the **fourth data row**. See `gait_fields` in `R/analysis.R` for column names and units. Verify which paw and summary statistic the `Paw` and `Statistics` fields represent. To reproduce the original single-file selection, use `fields = c("GMSF", "AM")`. Batch processing now preserves input order and uses a valid worksheet name instead of the original reverse ordering and invalid sheet name.
- **DeepLabCut:** The first three rows identify the model, landmarks and coordinate fields. The first column holds frame IDs. The next four x/y/likelihood triplets must represent **hand, wrist, elbow and shoulder**, in that order. The script uses only those four triplets and checks the column structure, not the anatomical labels. It negates y and discards frames with a missing coordinate or any likelihood below 0.95, without interpolation. The trajectory plot shows the first 12 valid frames by default.
- **Angle conventions:** Shoulder angle is measured from vertical and is positive when the elbow lies to the right of the shoulder. For a horizontal segment pointing left, the original code applied two sign reversals, giving +90°. This behavior is preserved; verify it before formal analysis. Elbow angle follows the law of cosines. Wrist angle is the supplement of the interior angle, with its sign determined by the original slope rule. If degenerate geometry or an undefined slope produces an invalid angle, the summary calculation stops rather than substituting zero.
- **Range of motion:** For each joint, `max` and `min` are **tail means** over angles at or above the 95th percentile and at or below the 5th percentile, respectively, including ties. The `extent` is their difference in degrees. It is neither the range of individual frame values nor the difference between percentiles.
- **Changes from the notebooks:** The code now compares likelihoods numerically, handles empty exclusion lists when all frames pass, clamps the inverse cosine input to its valid range to account for rounding, and appends the original frame ID as the last column. The merge function distinguishes CSV from Excel files and accepts only angle tables whose first three columns are named `shoulder`, `elbow` and `wrist`, in that order. Raw DLC exports are not angle tables.

Synthetic tests cannot replace checks against original samples. Before formal use, verify the column order, landmark orientation and frame selection, and compare the results with previous analyses.
