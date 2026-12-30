# 在项目根目录加载。不得使用原始数据目录作为输出目录。
source("R/analysis.R", encoding = "UTF-8")

save_table <- function(tab, path) {
  if (file.exists(path)) stop("Refusing to overwrite: ", path)
  if (!dir.exists(dirname(path))) dir.create(dirname(path), recursive = TRUE)
  openxlsx::write.xlsx(tab, file = path, sheetName = "Sheet1", overwrite = FALSE)
  invisible(path)
}

extract_gait <- function(files, output, fields = gait_fields) {
  stopifnot(length(files) > 0)
  rows <- lapply(files, function(path) {
    tab <- readxl::read_excel(path, sheet = 1)
    gait_row(tab, tools::file_path_sans_ext(basename(path)), fields)
  })
  save_table(do.call(rbind, rows), output)
}

analyse_dlc <- function(file, output_dir, threshold = 0.95) {
  id <- tools::file_path_sans_ext(basename(file))
  points <- read_dlc(file, threshold)
  angles <- joint_angles(points)
  index <- angle_index(angles, id)
  # 前三列保持原始顺序，在末尾补帧号便于本地核查。
  save_table(data.frame(angles, frame = points$frame), file.path(output_dir, paste0(id, ".xlsx")))
  save_table(index, file.path(output_dir, paste0(id, "_index.xlsx")))
  invisible(index)
}

merge_angles <- function(files, output) {
  stopifnot(length(files) > 0)
  rows <- lapply(files, function(path) {
    tab <- if (tolower(tools::file_ext(path)) == "csv") read.csv(path) else readxl::read_excel(path)
    if (!identical(names(tab)[1:3], c("shoulder", "elbow", "wrist"))) {
      stop("Expected an angle table, not raw coordinates or a summary: ", path)
    }
    tab[, 1:3]
  })
  save_table(do.call(rbind, rows), output)
}
