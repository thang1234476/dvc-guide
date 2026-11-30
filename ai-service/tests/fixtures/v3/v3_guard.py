"""Deterministic grounding checks; not a semantic/legal correctness proof."""
import re
from decimal import Decimal, InvalidOperation

NORM = lambda text: re.sub(r'\s+', ' ', re.sub(r'[^\w\s]', ' ', text.lower())).strip()
_VALID = re.compile(
    r'(?<!phát )(?<!thể )\bhiện hành\b(?! vi)|đang áp dụng|mới nhất|'
    r'(quy định|văn bản|luật|nghị định|thông tư|nghị quyết|quyết định|thủ tục|căn cứ)[^.\n]{0,40}(còn|đang|vẫn|có)\s+hiệu lực', re.I)
_WORDS = {'một': '1', 'hai': '2', 'ba': '3', 'bốn': '4', 'năm': '5', 'sáu': '6', 'bảy': '7', 'tám': '8', 'chín': '9', 'mười': '10'}
_TIME = re.compile(r'(?<!\w)(\d[\d.,]*|một|hai|ba|bốn|năm|sáu|bảy|tám|chín|mười)\s*(ngày\s+làm\s+việc|ngày|tháng|năm|giờ|tuổi|phút)\b', re.I)
_MONEY = re.compile(r'(?<!\w)(\d[\d.,]*)\s*(VND|VNĐ|đồng|USD|đô\s+la\s+Mỹ|\$)(?!\w)', re.I)
_NUM = re.compile(r'\d[\d.,]*')


def number(raw):
    raw = _WORDS.get(raw.lower(), raw).rstrip('.,')
    if re.fullmatch(r'\d{1,3}(?:[.,]\d{3})+', raw):
        raw = raw.replace('.', '').replace(',', '')
    elif ',' in raw and '.' in raw:
        decimal_separator = ',' if raw.rfind(',') > raw.rfind('.') else '.'
        raw = raw.replace('.' if decimal_separator == ',' else ',', '').replace(decimal_separator, '.')
    else:
        raw = raw.replace(',', '.')
    try:
        return format(Decimal(raw).normalize(), 'f')
    except InvalidOperation:
        return raw


def time_pairs(text):
    return {(number(m[1]), re.sub(r'\s+', ' ', m[2].lower())) for m in _TIME.finditer(text)}


def money_pairs(text):
    result = set()
    for match in _MONEY.finditer(text):
        unit = re.sub(r'\s+', ' ', match[2].lower())
        unit = 'VND' if unit in ('vnd', 'vnđ', 'đồng') else 'USD' if unit in ('usd', 'đô la mỹ') else unit
        result.add((number(match[1]), unit))
    return result


def cited_names(answer, names):
    match = re.search(r'^Nguồn:\s*(.+)$', answer, re.M)
    if not match:
        return []
    remaining = NORM(match[1])
    found = []
    for name in sorted(set(names), key=len, reverse=True):
        normalized = NORM(name)
        pattern = r'(?<!\w)' + re.escape(normalized) + r'(?!\w)'
        if re.search(pattern, remaining):
            found.append(name)
            remaining = re.sub(pattern, ' ', remaining)
    remaining = re.sub(r'\b(?:và|va)\b', ' ', remaining).strip()
    return found if not remaining else []


def verify_answer(answer, context, names):
    if not answer.strip() or not answer.split('Nguồn:', 1)[0].strip():
        return False, 'đáp án rỗng'
    if _VALID.search(answer):
        return False, 'khẳng định hiệu lực'
    if time_pairs(answer) - time_pairs(context):
        return False, 'số hoặc đơn vị thời gian/độ tuổi không có trong nguồn'
    if money_pairs(answer) - money_pairs(context):
        return False, 'số tiền hoặc đơn vị tiền không có trong nguồn'
    numbers = lambda text: {number(x) for x in _NUM.findall(text)}
    missing = [x for x in numbers(answer) - numbers(context) if len(x.lstrip('0')) >= 2]
    if missing:
        return False, 'số không có trong nguồn: ' + str(sorted(missing))
    if not cited_names(answer, names):
        return False, 'Nguồn không khớp hoặc chứa nguồn ngoài ngữ cảnh'
    return True, ''
