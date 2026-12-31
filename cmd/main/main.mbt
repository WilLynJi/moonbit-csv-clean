///|
/// Demo entry point: cleans a small built-in sample and prints the result
/// plus the Chinese change log. Run with `moon run cmd/main`.
fn main {
  let sample =
    #|order_id, name ,postcode,order_date
    #|A1001,  Li Wei ,010001,2026/12/01
    #|A1002,Zhang Min,200001,01-12-2026
    #|A1001,Li Wei,010001,2026-12-01
    #|
    #|A1003,Wang Fang,051000,2026.12.03
    #|A1004,Chen Jie,310001,05/12/2026
    #|
  let result = @lib.clean_csv(sample)
  println("=== 清洗后 CSV ===")
  println(result.output)
  println("=== 变更日志 ===")
  println(result.changelog)
}
