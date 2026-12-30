# 姿态和步态仪分析互相独立。输入与输出由调用者指定。
gait_fields <- c(
  "Paw", "Statistics", "Swing Speed (cm/s)", "Swing (s)", "Single Stance (s)",
  "Print Width (cm)", "Print Length (cm)", "Toe Spread (cm)",
  "Paw Angle Body Axis (°)", "Paw Angle Movement Vector (°)",
  "Stride Length (cm)", "Print Area (cm²)", "Stand (s)", "Intermediate Toe Spread (cm)"
)

gait_row <- function(tab, id, fields = gait_fields) {
  missing <- setdiff(fields, names(tab))
  if (length(missing)) stop(id, ": missing fields: ", paste(missing, collapse = ", "))
  if (nrow(tab) < 4L) stop(id, ": expected at least four data rows")
  data.frame(name = id, tab[4L, fields, drop = FALSE], check.names = FALSE, row.names = NULL)
}

read_dlc <- function(path, threshold = 0.95) {
  # DeepLabCut CSV：前三行 scorer / bodyparts / coords，首列为帧号。
  raw <- read.csv(path, header = FALSE, colClasses = "character", check.names = FALSE)
  if (nrow(raw) < 4L || ncol(raw) < 13L) stop("Expected 3 header rows and 4 landmarks")
  if (!all(tolower(trimws(unlist(raw[3, 2:13]))) == rep(c("x", "y", "likelihood"), 4))) {
    stop("Expected four x, y, likelihood triples")
  }
  m <- do.call(cbind, lapply(raw[-(1:3), 2:13], as.numeric))
  if (any(m[, c(3,6,9,12)] > 1 | m[, c(3,6,9,12)] < 0, na.rm = TRUE)) {
    stop("Likelihood outside [0, 1]")
  }
  keep <- rowSums(!is.finite(m)) == 0 & rowSums(m[, c(3,6,9,12), drop = FALSE] < threshold) == 0
  if (!any(keep)) stop("No valid frames")
  xy <- m[keep, c(1,2,4,5,7,8,10,11), drop = FALSE]
  colnames(xy) <- c("hx","hy","wx","wy","ex","ey","sx","sy")
  xy[, c(2,4,6,8)] <- -xy[, c(2,4,6,8)]
  data.frame(frame = raw[-(1:3), 1][keep], xy)
}

distance <- function(x1, y1, x2, y2) sqrt((x2 - x1)^2 + (y2 - y1)^2)

inner_angle <- function(a, b, c) {
  cosine <- (a^2 + b^2 - c^2) / (2 * a * b)
  cosine[a == 0 | b == 0] <- NA_real_
  acos(pmin(1, pmax(-1, cosine))) * 180 / pi
}

joint_angles <- function(points) {
  with(points, {
    dx <- ex - sx
    dy <- ey - sy
    shoulder <- sign(dx) * atan2(abs(dx), abs(dy)) * 180 / pi
    # 原稿左向水平分支两次取负，保留该特例，勿直接改为 -90。
    shoulder[dy == 0 & dx < 0] <- 90
    shoulder[dy == 0 & dx == 0] <- NA_real_
    upper <- distance(sx, sy, ex, ey)
    fore <- distance(ex, ey, wx, wy)
    elbow <- inner_angle(upper, fore, distance(wx, wy, sx, sy))
    magnitude <- 180 - inner_angle(fore, distance(wx, wy, hx, hy), distance(hx, hy, ex, ey))
    k1 <- (wy - ey) / (wx - ex)
    k2 <- (hy - ey) / (hx - ex)
    direction <- (k2 - k1) / (1 + k2 * k1)
    wrist <- -sign(direction) * magnitude
    wrist[is.na(wrist)] <- NA_real_
    data.frame(shoulder, elbow, wrist)
  })
}

angle_index <- function(angles, id) {
  out <- data.frame(name = id)
  for (joint in c("shoulder", "elbow", "wrist")) {
    x <- angles[[joint]]
    if (!is.numeric(x) || !length(x) || any(!is.finite(x))) {
      stop(joint, ": invalid angle; inspect coordinates and sign rule before summarising")
    }
    high <- mean(x[x >= quantile(x, 0.95)])
    low <- mean(x[x <= quantile(x, 0.05)])
    out[paste0(joint, c("_max", "_min", "_extent"))] <- list(high, low, high - low)
  }
  out
}

plot_pose <- function(points, n = 12L) {
  x <- as.matrix(points[c("sx", "ex", "wx", "hx")])
  y <- as.matrix(points[c("sy", "ey", "wy", "hy")])
  plot(NA, xlim = range(x), ylim = range(y), xlab = "X", ylab = "Y", asp = 1)
  for (i in seq_len(min(n, nrow(x)))) lines(x[i, ], y[i, ], type = "b", pch = 16, col = "blue")
}
