///|
test "clean_csv dedupes, drops empty rows, trims and normalizes dates" {
  let input =
    #|order_id, name ,postcode,order_date
    #|A1001,  Li Wei ,010001,2026/12/01
    #|A1002,Zhang Min,200001,01-12-2026
    #|A1001,Li Wei,010001,2026-12-01
    #|
    #|A1003,Wang Fang,051000,2026.12.03
    #|A1004,Chen Jie,310001,05/12/2026
    #|
  let result = @moonbit-csv-clean.clean_csv(input)
  assert_eq(result.input_rows, 5)
  assert_eq(result.output_rows, 4)
  assert_eq(result.duplicates_removed, 1)
  assert_eq(result.empty_removed, 1)
  assert_eq(
    result.output,
    "order_id,name,postcode,order_date\n" +
    "A1001,Li Wei,010001,2026-12-01\n" +
    "A1002,Zhang Min,200001,2026-12-01\n" +
    "A1003,Wang Fang,051000,2026-12-03\n" +
    "A1004,Chen Jie,310001,2026-12-05\n",
  )
}

///|
test "normalize_date accepts documented formats, day-first when ambiguous" {
  assert_eq(@moonbit-csv-clean.normalize_date("2026/1/5"), "2026-01-05")
  assert_eq(@moonbit-csv-clean.normalize_date("2026.01.05"), "2026-01-05")
  assert_eq(@moonbit-csv-clean.normalize_date("2026-01-05"), "2026-01-05")
  assert_eq(@moonbit-csv-clean.normalize_date("05-01-2026"), "2026-01-05")
  assert_eq(@moonbit-csv-clean.normalize_date("05/01/2026"), "2026-01-05")
  assert_eq(@moonbit-csv-clean.normalize_date("29/02/2028"), "2028-02-29")
}

///|
test "normalize_date leaves invalid or non-date fields unchanged" {
  assert_eq(@moonbit-csv-clean.normalize_date("2026-13-01"), "2026-13-01")
  assert_eq(@moonbit-csv-clean.normalize_date("30/02/2026"), "30/02/2026")
  assert_eq(@moonbit-csv-clean.normalize_date("010001"), "010001")
  assert_eq(@moonbit-csv-clean.normalize_date("hello"), "hello")
}

///|
test "quoted fields with commas survive a round trip" {
  let input = "id,note\n1,\"hello, world\"\n2,\"say \"\"hi\"\"\"\n"
  let result = @moonbit-csv-clean.clean_csv(input)
  assert_eq(result.output, input)
  assert_eq(result.output_rows, 2)
}

///|
test "empty input produces empty output and zero counts" {
  let result = @moonbit-csv-clean.clean_csv("")
  assert_eq(result.output, "")
  assert_eq(result.input_rows, 0)
  assert_eq(result.output_rows, 0)
}
