#' Compute a Cryptographic SHA-256 Digest
#'
#' Computes a FIPS 180-4 SHA-256 hexadecimal digest of a file, raw vector,
#' character string, or arbitrary serialisable R object. Used to stamp audit
#' trails of input datasets and YAML rule configurations without external
#' cryptographic package dependencies.
#'
#' @param x Character string, raw vector, or R object (when `file = FALSE`), or
#'   a path to an existing file (when `file = TRUE`).
#' @param file Logical scalar: if `TRUE`, `x` is treated as a file path and
#'   hashed byte-for-byte from disk.
#'
#' @return A 64-character lowercase hexadecimal SHA-256 string.
#' @export
#'
#' @examples
#' sha256_digest("abc")
sha256_digest <- function(x, file = FALSE) {
  file <- check_logical_scalar(file, "file")
  if (file) {
    if (!is.character(x) || length(x) != 1L || is.na(x) || !file.exists(x)) {
      stop("`x` must be a path to an existing file when `file = TRUE`.", call. = FALSE)
    }
    path_norm <- normalizePath(x, mustWork = TRUE)
    if (use_cpp_engine("auto")) {
      return(cpp_sha256_file(path_norm))
    }
    con <- file(path_norm, "rb")
    on.exit(close(con), add = TRUE)
    bytes <- raw(0)
    repeat {
      chunk <- readBin(con, what = "raw", n = 65536L)
      if (length(chunk) == 0L) break
      bytes <- c(bytes, chunk)
    }
    return(sha256_raw_r(bytes))
  }

  raw_bytes <- if (is.raw(x)) {
    x
  } else if (is.character(x) && length(x) == 1L && !is.na(x)) {
    charToRaw(enc2utf8(x))
  } else {
    serialize(x, connection = NULL, xdr = TRUE)
  }

  if (use_cpp_engine("auto")) {
    cpp_sha256_raw(raw_bytes)
  } else {
    sha256_raw_r(raw_bytes)
  }
}

# Pure-R FIPS 180-4 SHA-256 fallback using (hi16, lo16) pairs to avoid R's
# NA_integer_ (-2^31 = 0x80000000) signed-32-bit trap in WebR.
sha256_raw_r <- function(bytes) {
  k_dbl <- c(
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  )
  h_dbl <- c(0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
             0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19)

  split16 <- function(v) c(as.integer(floor(v / 65536)), as.integer(v %% 65536))
  k <- lapply(k_dbl, split16)
  h <- lapply(h_dbl, split16)

  xor32 <- function(x, y) c(bitwXor(x[1L], y[1L]), bitwXor(x[2L], y[2L]))
  and32 <- function(x, y) c(bitwAnd(x[1L], y[1L]), bitwAnd(x[2L], y[2L]))
  not32 <- function(x) c(bitwXor(x[1L], 65535L), bitwXor(x[2L], 65535L))
  add32 <- function(...) {
    lo <- 0L; hi <- 0L
    for (z in list(...)) {
      lo <- lo + z[2L]
      hi <- hi + z[1L]
    }
    hi <- (hi + (lo %/% 65536L)) %% 65536L
    c(hi, lo %% 65536L)
  }
  shr32 <- function(x, n) {
    val <- x[1L] * 65536 + x[2L]
    split16(floor(val / 2^n))
  }
  rotr32 <- function(x, n) {
    if (n < 16L) {
      hi <- bitwAnd(bitwOr(bitwShiftR(x[1L], n), bitwShiftL(x[2L], 16L - n)), 65535L)
      lo <- bitwAnd(bitwOr(bitwShiftR(x[2L], n), bitwShiftL(x[1L], 16L - n)), 65535L)
    } else if (n == 16L) {
      hi <- x[2L]; lo <- x[1L]
    } else {
      m <- n - 16L
      hi <- bitwAnd(bitwOr(bitwShiftR(x[2L], m), bitwShiftL(x[1L], 16L - m)), 65535L)
      lo <- bitwAnd(bitwOr(bitwShiftR(x[1L], m), bitwShiftL(x[2L], 16L - m)), 65535L)
    }
    c(hi, lo)
  }

  n <- length(bytes)
  bit_hi <- floor((n * 8) / 4294967296)
  bit_lo <- (n * 8) %% 4294967296
  pad_zeros <- (56L - ((n + 1L) %% 64L)) %% 64L
  len_bytes <- raw(8L)
  for (i in 1:4) len_bytes[i] <- as.raw(floor(bit_hi / 2^(8 * (4 - i))) %% 256)
  for (i in 1:4) len_bytes[4 + i] <- as.raw(floor(bit_lo / 2^(8 * (4 - i))) %% 256)
  msg <- c(bytes, as.raw(0x80), raw(pad_zeros), len_bytes)

  n_blocks <- length(msg) %/% 64L
  w <- vector("list", 64L)
  for (blk in seq_len(n_blocks)) {
    off <- (blk - 1L) * 64L
    for (i in 1:16) {
      b0 <- as.integer(msg[off + 4L * (i - 1L) + 1L])
      b1 <- as.integer(msg[off + 4L * (i - 1L) + 2L])
      b2 <- as.integer(msg[off + 4L * (i - 1L) + 3L])
      b3 <- as.integer(msg[off + 4L * (i - 1L) + 4L])
      w[[i]] <- c(b0 * 256L + b1, b2 * 256L + b3)
    }
    for (i in 17:64) {
      s0 <- xor32(xor32(rotr32(w[[i - 15L]], 7L), rotr32(w[[i - 15L]], 18L)), shr32(w[[i - 15L]], 3L))
      s1 <- xor32(xor32(rotr32(w[[i - 2L]], 17L), rotr32(w[[i - 2L]], 19L)), shr32(w[[i - 2L]], 10L))
      w[[i]] <- add32(w[[i - 16L]], s0, w[[i - 7L]], s1)
    }
    a <- h[[1]]; b <- h[[2]]; cc <- h[[3]]; d <- h[[4]]
    e <- h[[5]]; f <- h[[6]]; g <- h[[7]]; hh <- h[[8]]
    for (i in 1:64) {
      S1 <- xor32(xor32(rotr32(e, 6L), rotr32(e, 11L)), rotr32(e, 25L))
      ch <- xor32(and32(e, f), and32(not32(e), g))
      t1 <- add32(hh, S1, ch, k[[i]], w[[i]])
      S0 <- xor32(xor32(rotr32(a, 2L), rotr32(a, 13L)), rotr32(a, 22L))
      maj <- xor32(xor32(and32(a, b), and32(a, cc)), and32(b, cc))
      t2 <- add32(S0, maj)
      hh <- g; g <- f; f <- e; e <- add32(d, t1)
      d <- cc; cc <- b; b <- a; a <- add32(t1, t2)
    }
    h <- list(add32(h[[1]], a), add32(h[[2]], b), add32(h[[3]], cc), add32(h[[4]], d),
              add32(h[[5]], e), add32(h[[6]], f), add32(h[[7]], g), add32(h[[8]], hh))
  }
  paste(vapply(h, function(z) sprintf("%04x%04x", z[1L], z[2L]), character(1)), collapse = "")
}

#' Build an Immutable Forensic Audit Stamp
#'
#' Creates a structured audit trail recording the exact `gradetrige` package
#' version, UTC timestamp, SHA-256 hash of the input data or file, and SHA-256
#' hash and version of the active YAML GRADE rule profile.
#'
#' @param input_object R object or raw input table used in the evaluation.
#' @param rules Validated `"grade_rules"` object.
#' @param input_file Optional path to the original source file on disk.
#'
#' @return A list of class `"gradetrige_audit_trail"`.
#' @export
build_audit_trail <- function(input_object, rules, input_file = NULL) {
  pkg_ver <- tryCatch(
    as.character(utils::packageVersion("gradetrige")),
    error = function(e) "0.1.0"
  )
  file_hash <- if (!is.null(input_file) && file.exists(input_file)) {
    sha256_digest(input_file, file = TRUE)
  } else {
    NA_character_
  }
  rules_clean <- unclass(rules)
  rules_clean$source_path <- NULL
  rules_clean$source_sha256 <- NULL

  structure(
    list(
      gradetrige_version = pkg_ver,
      timestamp_utc = format(as.POSIXct(Sys.time(), tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ"),
      input_file = if (is.null(input_file)) NA_character_ else basename(input_file),
      input_file_sha256 = file_hash,
      input_data_sha256 = sha256_digest(input_object, file = FALSE),
      rules_profile = if (!is.null(rules$profile_id)) rules$profile_id else "custom",
      rules_schema_version = rules$schema_version,
      rules_sha256 = sha256_digest(rules_clean, file = FALSE),
      rules_source_file_sha256 = if (!is.null(rules$source_sha256) && !is.na(rules$source_sha256)) {
        rules$source_sha256
      } else {
        NA_character_
      }
    ),
    class = "gradetrige_audit_trail"
  )
}
