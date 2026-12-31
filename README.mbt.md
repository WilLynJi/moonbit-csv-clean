# moonbit-csv-clean

一个小而确定的 CSV 数据清洗工具，用 MoonBit 实现。给它一份从表格/系统导出的乱 CSV，它返回清洗后的 CSV 和一份中文变更日志：删了多少重复行、多少空行，进出各多少行，一眼能对账。

## 功能

- **BOM 处理**：输入开头带 UTF-8 BOM（Excel 导出常见）时自动剥离，不污染表头第一个字段。
- **去空行**：所有字段都为空的行删除并计数。
- **字段 trim**：每个字段去掉首尾空格/制表符，表头同样处理。
- **去重**：首列非空时按首列值去重（订单号场景），首列为空时按整行去重；保留第一次出现的行。
- **日期统一**：`YYYY/MM/DD`、`YYYY.MM.DD`、`YYYY-MM-DD`、`DD-MM-YYYY`、`DD/MM/YYYY` 统一转成 `YYYY-MM-DD`。歧义规则写死：首段是 4 位数字按年-月-日，否则按日/月/年，绝不按月/日/年猜。无效日期（如 13 月、2 月 30 日）原样保留，不乱改。
- **保留前导零**：字段全程按字符串处理，邮编 `010001`、电话等不会被吃掉开头的 0。
- **引号字段**：支持带逗号的引号字段和双写引号转义，输出时按需重新加引号。
- **中文变更日志**：数据行输入/输出行数、删除重复行数、删除空行数。输入行数包含空行与重复行，恒有 输入 = 输出 + 删除重复 + 删除空行，可直接对账。

第一行非空行视为表头，保留并 trim，不参与去重；表头前的空行忽略且不计数。

## 运行

需要 MoonBit 工具链（`moon`）。

```bash
moon test        # 跑全部测试
moon run cmd/main  # 运行内置示例，打印清洗结果和变更日志
```

## 示例

输入（`examples/input.csv`）：

```csv
order_id, name ,postcode,order_date
A1001,  Li Wei ,010001,2026/12/01
A1002,Zhang Min,200001,01-12-2026
A1001,Li Wei,010001,2026-12-01

A1003,Wang Fang,051000,2026.12.03
A1004,Chen Jie,310001,05/12/2026
```

输出（`examples/output.csv`）：

```csv
order_id,name,postcode,order_date
A1001,Li Wei,010001,2026-12-01
A1002,Zhang Min,200001,2026-12-01
A1003,Wang Fang,051000,2026-12-03
A1004,Chen Jie,310001,2026-12-05
```

变更日志：

```text
变更日志：数据行输入 6 行，输出 4 行；删除重复行 1 行，删除空行 1 行；字段已去首尾空格，日期已统一为 YYYY-MM-DD，前导零保留。
```

## 作为库使用

```moonbit nocheck
let result = @moonbit-csv-clean.clean_csv(csv_text)
println(result.output)
println(result.changelog)
```

`CleanResult` 包含 `output`、`input_rows`、`output_rows`、`duplicates_removed`、`empty_removed`、`changelog`。另有公开函数 `normalize_date` 可单独统一日期字段。

## 验收标准

- `moon test` 全部通过（7 个测试：清洗主流程与对账、日期格式、无效日期保留、引号字段往返、BOM 剥离、尾随逗号与引号后空白、空输入）。
- `moon run cmd/main` 输出与上文示例一致。

## AI 辅助披露

本项目由 AI 辅助编写（代码生成、测试与文档），人工审查清洗规则与测试结果。清洗规则、日期歧义处理和验收标准均在上文写明，可复现验证。

## 许可证

Apache-2.0（沿用官方 `moon new` 骨架自带 LICENSE）。

## 已知限制

- 不支持引号字段内包含换行的多行 CSV（按行解析）；普通导出文件不受影响。
- 日期规范化对所有字段生效，形如日期的编号字段也会被转换，使用前请确认。
