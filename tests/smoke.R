if (.Platform$OS.type == "windows" && !l10n_info()[["UTF-8"]]) {
  invisible(Sys.setlocale("LC_CTYPE", "en_US.UTF-8"))
}
source("R/batch.R", encoding = "UTF-8")

# 只使用合成值；输出写入 R 会话临时目录。
d <- tempfile("smoke-")
dir.create(d)
path <- file.path(d, "pose.csv")
frame <- function(i, likelihood) c(i, 2, 0, likelihood, 2, 1, 1, 1, 1, 1, 1, 2, 1)
pose <- rbind(c("scorer", rep("demo", 12)),
              c("bodyparts", rep(c("hand", "wrist", "elbow", "shoulder"), each = 3)),
              c("coords", rep(c("x", "y", "likelihood"), 4)),
              frame(0, 1), frame(1, 0.949), frame(2, 0.95))
write.table(pose, path, sep = ",", quote = FALSE, col.names = FALSE, row.names = FALSE)
p <- read_dlc(path)
a <- joint_angles(p)
stopifnot(identical(p$frame, c("0", "2")), nrow(read_dlc(path, 0)) == 3,
          all(a$shoulder == 0), all(abs(a$elbow - 90) < 1e-8), all(abs(a$wrist + 90) < 1e-8))
p$sx <- 2
p$sy <- p$ey
stopifnot(all(joint_angles(p)$shoulder == 90))
i <- angle_index(data.frame(shoulder = 0:20, elbow = 20:0, wrist = -10:10), "demo")
stopifnot(i$shoulder_max == 19.5, i$elbow_min == 0.5, i$wrist_extent == 19)
g <- as.data.frame(matrix(1:4, 4, length(gait_fields)))
names(g) <- gait_fields
stopifnot(gait_row(g, "test")$Paw == 4)
message("Core checks passed")
if (requireNamespace("openxlsx", quietly = TRUE) && requireNamespace("readxl", quietly = TRUE)) {
  save_table(g, file.path(d, "walk.xlsx"))
  extract_gait(file.path(d, "walk.xlsx"), file.path(d, "gait.xlsx"))
  analyse_dlc(path, file.path(d, "angles"))
  merge_angles(file.path(d, "angles", "pose.xlsx"), file.path(d, "combined.xlsx"))
  stopifnot(readxl::read_excel(file.path(d, "gait.xlsx"))$Paw == 4,
            nrow(readxl::read_excel(file.path(d, "combined.xlsx"))) == 2,
            readxl::read_excel(file.path(d, "angles", "pose_index.xlsx"))$wrist_extent == 0)
  message("Excel checks passed")
} else message("Excel checks skipped: install readxl and openxlsx")
