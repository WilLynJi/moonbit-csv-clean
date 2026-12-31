///|
/// moonbit-csv-clean: a small, predictable CSV cleaning library.
///
/// Cleaning rules (also documented in README):
/// - A leading UTF-8 BOM (U+FEFF, common in Excel exports) is stripped so it
///   does not pollute the first header field.
/// - The first non-empty line is the header; its fields are trimmed and kept.
///   Blank lines before the header are ignored and not counted.
/// - Empty rows (every field blank after trim) are removed and counted.
///   `input_rows` counts every data row after the header, including empty
///   and duplicate rows, so the counts always reconcile:
///   input_rows = output_rows + duplicates_removed + empty_removed.
/// - Every field is trimmed of surrounding spaces/tabs. Fields stay strings,
///   so leading zeros in postcodes / phone numbers are preserved.
/// - Deduplication: if the first column is non-empty, rows are deduplicated
///   by that first-column value (order-id style); otherwise by the whole row.
///   The first occurrence wins.
/// - Date fields are normalized to YYYY-MM-DD. Accepted inputs:
///   YYYY/MM/DD, YYYY.MM.DD, YYYY-MM-DD, DD-MM-YYYY, DD/MM/YYYY.
///   Ambiguity rule: a 4-digit first part means year-first; otherwise the
///   format is day-first (DD/MM/YYYY), never month-first. Invalid dates
///   (e.g. month 13, Feb 30) are left unchanged.
/// - Quoted fields containing commas and doubled quotes are supported on
///   input and re-quoted on output when needed.
#derive(Eq, Debug)
pub(all) struct CleanResult {
  output : String
  input_rows : Int32
  output_rows : Int32
  duplicates_removed : Int32
  empty_removed : Int32
  changelog : String
}

///|
fn trim_field(s : String) -> String {
  s.trim().to_owned()
}

///|
/// Strip a single leading UTF-8 BOM (U+FEFF) if present.
fn strip_bom(input : String) -> String {
  let mut out = ""
  let mut first = true
  for c in input {
    if first {
      first = false
      if c.to_int() == 65279 {
        continue
      }
    }
    out = out + c.to_string()
  }
  out
}

///|
/// Split input into lines, tolerating CRLF. A single trailing newline does
/// not produce a phantom empty row.
fn split_lines(input : String) -> Array[String] {
  let lines : Array[String] = []
  let mut current = ""
  for c in input {
    if c == '\n' {
      lines.push(current)
      current = ""
    } else if c != '\r' {
      current = current + c.to_string()
    }
  }
  if current != "" {
    lines.push(current)
  }
  lines
}

///|
/// Parse one CSV line into fields, supporting double-quoted fields with
/// embedded commas and doubled quotes ("").
fn parse_csv_line(line : String) -> Array[String] {
  let fields : Array[String] = []
  let chars = line.to_array()
  let mut field = ""
  let mut in_quotes = false
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < chars.length() && chars[i + 1] == '"' {
          field = field + "\""
          i += 2
        } else {
          in_quotes = false
          i += 1
        }
      } else {
        field = field + c.to_string()
        i += 1
      }
    } else if c == '"' && trim_field(field) == "" {
      in_quotes = true
      field = ""
      i += 1
    } else if c == ',' {
      fields.push(trim_field(field))
      field = ""
      i += 1
    } else {
      field = field + c.to_string()
      i += 1
    }
  }
  fields.push(trim_field(field))
  fields
}

///|
fn needs_quotes(field : String) -> Bool {
  for c in field {
    if c == ',' || c == '"' || c == '\n' {
      return true
    }
  }
  false
}

///|
fn render_field(field : String) -> String {
  if !needs_quotes(field) {
    return field
  }
  let mut out = "\""
  for c in field {
    if c == '"' {
      out = out + "\"\""
    } else {
      out = out + c.to_string()
    }
  }
  out + "\""
}

///|
fn render_row(fields : Array[String]) -> String {
  let mut out = ""
  for i = 0; i < fields.length(); i = i + 1 {
    if i > 0 {
      out = out + ","
    }
    out = out + render_field(fields[i])
  }
  out
}

///|
fn is_all_digits(s : String) -> Bool {
  if s == "" {
    return false
  }
  for c in s {
    if c < '0' || c > '9' {
      return false
    }
  }
  true
}

///|
fn parse_int(s : String) -> Int32 {
  let mut value = 0
  for c in s {
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  value
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 =>
      if (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 {
        29
      } else {
        28
      }
    _ => 0
  }
}

///|
/// Normalize a date field to YYYY-MM-DD, or return it unchanged when it is
/// not a recognized, valid date. See the module doc for the ambiguity rule.
pub fn normalize_date(field : String) -> String {
  let separators : Array[Char] = ['/', '-', '.']
  for sep in separators {
    let parts : Array[String] = []
    let mut current = ""
    for c in field {
      if c == sep {
        parts.push(current)
        current = ""
      } else {
        current = current + c.to_string()
      }
    }
    parts.push(current)
    if parts.length() == 3 &&
      is_all_digits(parts[0]) &&
      is_all_digits(parts[1]) &&
      is_all_digits(parts[2]) {
      let mut year = 0
      let mut month = 0
      let mut day = 0
      if parts[0].length() == 4 {
        year = parse_int(parts[0])
        month = parse_int(parts[1])
        day = parse_int(parts[2])
      } else if parts[2].length() == 4 {
        day = parse_int(parts[0])
        month = parse_int(parts[1])
        year = parse_int(parts[2])
      } else {
        return field
      }
      if month < 1 || month > 12 || day < 1 || day > days_in_month(year, month) {
        return field
      }
      return year.to_string() + "-" + pad2(month) + "-" + pad2(day)
    }
  }
  field
}

///|
fn is_empty_row(fields : Array[String]) -> Bool {
  for field in fields {
    if field != "" {
      return false
    }
  }
  true
}

///|
/// Clean CSV text and return the cleaned CSV plus a Chinese change log.
pub fn clean_csv(input : String) -> CleanResult {
  let lines = split_lines(strip_bom(input))
  let mut header : Array[String] = []
  let mut have_header = false
  let mut input_rows = 0
  let mut duplicates_removed = 0
  let mut empty_removed = 0
  let seen : Array[String] = []
  let out_lines : Array[String] = []
  for line in lines {
    let fields = parse_csv_line(line)
    if is_empty_row(fields) {
      // Blank lines before the header are not data rows and not counted;
      // after the header they count toward input_rows so counts reconcile.
      if have_header {
        empty_removed += 1
        input_rows += 1
      }
      continue
    }
    if !have_header {
      header = fields
      have_header = true
      out_lines.push(render_row(header))
      continue
    }
    input_rows += 1
    let cleaned : Array[String] = []
    for field in fields {
      cleaned.push(normalize_date(field))
    }
    let key = if cleaned.length() > 0 && cleaned[0] != "" {
      "key:" + cleaned[0]
    } else {
      "row:" + render_row(cleaned)
    }
    let mut duplicate = false
    for existing in seen {
      if existing == key {
        duplicate = true
      }
    }
    if duplicate {
      duplicates_removed += 1
    } else {
      seen.push(key)
      out_lines.push(render_row(cleaned))
    }
  }
  let output_rows = if have_header { out_lines.length() - 1 } else { 0 }
  let mut output = ""
  for i = 0; i < out_lines.length(); i = i + 1 {
    if i > 0 {
      output = output + "\n"
    }
    output = output + out_lines[i]
  }
  if output != "" {
    output = output + "\n"
  }
  let changelog = "变更日志：数据行输入 " +
    input_rows.to_string() +
    " 行，输出 " +
    output_rows.to_string() +
    " 行；删除重复行 " +
    duplicates_removed.to_string() +
    " 行，删除空行 " +
    empty_removed.to_string() +
    " 行；字段已去首尾空格，日期已统一为 YYYY-MM-DD，前导零保留。"
  {
    output,
    input_rows,
    output_rows,
    duplicates_removed,
    empty_removed,
    changelog,
  }
}
