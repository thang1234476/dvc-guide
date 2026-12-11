#!/usr/bin/env python3
"""Convert data/dia_phuong/tinh_raw.csv and xa_raw.csv into dia_phuong_seed.csv."""

from __future__ import annotations

import csv
import re
import unicodedata
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
TINH_RAW = BASE_DIR / "tinh_raw.csv"
XA_RAW = BASE_DIR / "xa_raw.csv"
OUT_CSV = BASE_DIR / "dia_phuong_seed.csv"

NS_MAIN = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
NS = {"s": NS_MAIN}


def normalize_text(text: str) -> str:
    text = text.replace("\xa0", " ").replace("\u00d0", "\u0110")
    text = unicodedata.normalize("NFC", text)
    return " ".join(text.split())


def title_case_vietnamese(text: str) -> str:
    words = []
    for word in text.split():
        lower = word.lower()
        words.append(lower[0].upper() + lower[1:] if lower else "")
    return " ".join(words)


def normalize_province_name(raw_title: str) -> str:
    cleaned = normalize_text(raw_title)
    upper = cleaned.upper()
    if upper.startswith("THÀNH PHỐ "):
        rest = cleaned[len("THÀNH PHỐ "):]
        return "Thành phố " + title_case_vietnamese(rest)
    if upper.startswith("TỈNH "):
        rest = cleaned[len("TỈNH "):]
        return "Tỉnh " + title_case_vietnamese(rest)
    return title_case_vietnamese(cleaned)


def read_tinh_raw_codes(path: Path) -> list[str]:
    codes: list[str] = []
    # File gốc xuất dạng Windows-1252; chỉ lấy cột Mã số (cột thứ 2).
    with path.open("r", encoding="cp1252", newline="") as f:
        reader = csv.reader(f)
        header = next(reader, None)
        if header is None:
            return codes
        for row in reader:
            if not row or len(row) < 2:
                continue
            code = row[1].strip()
            if code:
                codes.append(code.zfill(2))
    return codes


def read_xlsx_rows(path: Path) -> list[tuple[int, str, str]]:
    with zipfile.ZipFile(path) as z:
        strings: list[str] = []
        if "xl/sharedStrings.xml" in z.namelist():
            s_root = ET.fromstring(z.read("xl/sharedStrings.xml"))
            for si in s_root.findall("s:si", NS):
                strings.append(
                    "".join(t.text or "" for t in si.iter(f"{{{NS_MAIN}}}t"))
                )

        sheet_root = ET.fromstring(z.read("xl/worksheets/sheet1.xml"))
        parsed_rows: list[tuple[int, str, str]] = []
        for row_el in sheet_root.findall(".//s:sheetData/s:row", NS):
            row_num = int(row_el.attrib.get("r", "0"))
            cols: dict[str, str] = {}
            for cell in row_el.findall("s:c", NS):
                ref = cell.attrib.get("r", "")
                m = re.match(r"([A-Z]+)", ref)
                if not m:
                    continue
                col = m.group(1)
                cell_type = cell.attrib.get("t")
                v = cell.find("s:v", NS)
                inline = cell.find("s:is", NS)
                if v is not None and v.text is not None:
                    val = strings[int(v.text)] if cell_type == "s" else v.text
                elif inline is not None:
                    val = "".join(t.text or "" for t in inline.iter(f"{{{NS_MAIN}}}t"))
                else:
                    val = ""
                cols[col] = val
            parsed_rows.append((row_num, cols.get("A", ""), cols.get("B", "")))
        return parsed_rows


def parse_summary(text: str) -> dict[str, int] | None:
    m = re.search(r"Tổng số đơn vị hành chính cấp xã:\s*(\d+)", text)
    if not m:
        return None
    total = int(m.group(1))
    xa_m = re.search(r"(\d+)\s+xã", text)
    phuong_m = re.search(r"(\d+)\s+phường", text)
    dackhu_m = re.search(r"(\d+)\s+đặc khu", text)
    return {
        "total": total,
        "xa": int(xa_m.group(1)) if xa_m else 0,
        "phuong": int(phuong_m.group(1)) if phuong_m else 0,
        "dac_khu": int(dackhu_m.group(1)) if dackhu_m else 0,
    }


def main() -> None:
    tinh_raw_codes = read_tinh_raw_codes(TINH_RAW)
    raw_rows = read_xlsx_rows(XA_RAW)

    provinces: list[dict] = []
    communes: list[dict] = []
    current_prov: dict | None = None
    unexpected_rows: list[tuple[int, str, str]] = []

    for row_num, col_a, col_b in raw_rows:
        a = normalize_text(col_a)
        b = normalize_text(col_b)

        if not a and not b:
            continue

        prov_match = re.match(r"^(\d{1,2})\.\s+(.+)$", a)
        if prov_match and not b:
            ma = prov_match.group(1).zfill(2)
            raw_title = prov_match.group(2)
            ten = normalize_province_name(raw_title)
            current_prov = {
                "ma": ma,
                "raw_title": raw_title,
                "ten": ten,
                "summary": None,
                "communes": [],
            }
            provinces.append(current_prov)
            continue

        if a.startswith("(Tổng số") and not b:
            if current_prov is not None:
                current_prov["summary"] = parse_summary(a)
            else:
                unexpected_rows.append((row_num, a, b))
            continue

        if a == "Mã số" and b == "Tên đơn vị hành chính":
            continue

        if a.isdigit() and b:
            ma_xa = a.zfill(5)
            ma_cha = current_prov["ma"] if current_prov is not None else ""
            item = {
                "ma": ma_xa,
                "ten": b,
                "cap": "xa",
                "ma_cha": ma_cha,
            }
            communes.append(item)
            if current_prov is not None:
                current_prov["communes"].append(item)
            continue

        unexpected_rows.append((row_num, a, b))

    # Write output CSV (UTF-8 without BOM)
    with OUT_CSV.open("w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["ma", "ten", "cap", "ma_cha"])
        for p in provinces:
            writer.writerow([p["ma"], p["ten"], "tinh", ""])
        for c in communes:
            writer.writerow([c["ma"], c["ten"], c["cap"], c["ma_cha"]])

    # 1. Print 34 normalized province names
    print("=== 1. DANH SACH TINH/THANH DA CHUAN HOA ===")
    for i, p in enumerate(provinces, 1):
        print(f"{i:2d}. {p['ma']} | {p['raw_title']} -> {p['ten']}")

    # 2. Compare province codes between tinh_raw.csv and xa_raw.csv
    xa_prov_codes = [p["ma"] for p in provinces]
    only_in_tinh = sorted(set(tinh_raw_codes) - set(xa_prov_codes))
    only_in_xa = sorted(set(xa_prov_codes) - set(tinh_raw_codes))
    print("\n=== 2. DOI CHIEU MA TINH (tinh_raw.csv vs xa_raw.csv) ===")
    print(f"So ma trong tinh_raw.csv: {len(tinh_raw_codes)} | trong xa_raw.csv: {len(xa_prov_codes)}")
    print(f"Chi co trong tinh_raw.csv: {only_in_tinh}")
    print(f"Chi co trong xa_raw.csv: {only_in_xa}")
    print(f"Thu tu khop nhau hoan toan: {tinh_raw_codes == xa_prov_codes}")

    # 3. Check per-province counts against summary line
    print("\n=== 3. KIEM TRA SO LUONG DON VI CAP XA THEO TUNG TINH ===")
    mismatches = []
    for p in provinces:
        summary = p["summary"]
        items = p["communes"]
        actual_total = len(items)
        actual_xa = sum(1 for x in items if x["ten"].startswith("Xã "))
        actual_phuong = sum(1 for x in items if x["ten"].startswith("Phường "))
        actual_dackhu = sum(1 for x in items if x["ten"].startswith("Đặc khu "))
        actual_other = actual_total - actual_xa - actual_phuong - actual_dackhu

        if summary is None:
            mismatches.append((p["ma"], p["ten"], "Thieu dong tong so"))
            continue

        ok = (
            actual_total == summary["total"]
            and actual_xa == summary["xa"]
            and actual_phuong == summary["phuong"]
            and actual_dackhu == summary["dac_khu"]
            and actual_other == 0
        )
        if not ok:
            mismatches.append(
                (
                    p["ma"],
                    p["ten"],
                    f"Dem=(tong:{actual_total}, xa:{actual_xa}, phuong:{actual_phuong}, dac_khu:{actual_dackhu}, khac:{actual_other}) "
                    f"vs TieuDe=(tong:{summary['total']}, xa:{summary['xa']}, phuong:{summary['phuong']}, dac_khu:{summary['dac_khu']})",
                )
            )

    if not mismatches:
        print("Tat ca 34 tinh khop 100% tong so, so xa, so phuong, so dac khu.")
    else:
        print(f"Co {len(mismatches)} tinh bi lech:")
        for ma, ten, detail in mismatches:
            print(f"  - {ma} ({ten}): {detail}")

    # 4. Global integrity checks
    all_codes = [p["ma"] for p in provinces] + [c["ma"] for c in communes]
    dup_codes = sorted([code for code, cnt in Counter(all_codes).items() if cnt > 1])
    prov_code_set = set(xa_prov_codes)
    orphans = [c for c in communes if not c["ma_cha"] or c["ma_cha"] not in prov_code_set]

    print("\n=== 4. TONG KET KIEM TRA ===")
    print(f"File dau ra       : {OUT_CSV}")
    print(f"Tong so tinh      : {len(provinces)} (ky vong: 34)")
    print(f"Tong so xa        : {len(communes)} (ky vong: 3321)")
    print(f"Dong bat thuong   : {len(unexpected_rows)}")
    if unexpected_rows:
        for r in unexpected_rows[:10]:
            print("  ", r)
    print(f"Ma bi trung       : {len(dup_codes)} -> {dup_codes}")
    print(f"Xa mo coi (no cha): {len(orphans)}")


if __name__ == "__main__":
    main()
