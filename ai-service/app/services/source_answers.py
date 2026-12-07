"""Focused source excerpts and labeled dossier overviews from the live catalog.

These routes run after retrieval/disambiguation. They preserve whole source rows
or paragraphs; broader or ambiguous questions fall through to the language model.
"""
from copy import deepcopy
from dataclasses import dataclass
import re

from app.services.forms import fold


@dataclass(frozen=True)
class SourceAnswer:
    answer: str
    flow: str
    warnings: tuple[str, ...] = ()


def _question(question, proc):
    text = fold(question)
    title = fold(proc.get('ten', ''))
    for variant in (title, re.sub(r'^thu tuc\s+', '', title)):
        if variant:
            text = re.sub(r'(?<!\w)' + re.escape(variant) + r'(?!\w)', ' ', text)
    return re.sub(r'\s+', ' ', text).strip()


def _paragraphs(proc):
    return [line.strip() for part in proc.get('trinh_tu') or []
            for line in part.splitlines() if line.strip()]


def _cite(body, proc, flow, warnings=()):
    answer = body.strip() + '\n\nNguồn: ' + proc['ten']
    if len(answer) > 11000:
        return None
    return SourceAnswer(answer, flow, tuple(warnings))


def identity_view(question, proc):
    """Keep identity rows plus contiguous same-group lookup/presentation exceptions."""
    q = _question(question, proc)
    if not re.search(r'\b(?:giay to tuy than|chung minh (?:ve )?nhan than)\b', q):
        return proc, []
    # A question can explicitly request another document category as well.
    if re.search(r'\b(?:cu tru|to khai|ly hon|tinh trang hon nhan|toan bo|tat ca|bo ho so)\b', q):
        return proc, []
    papers, selected = proc.get('ho_so') or [], set()
    for i, item in enumerate(papers):
        text = fold(item.get('ten') or '').lstrip('-*• ')
        identity = 'giay to tuy than' in text or 'chung minh ve nhan than' in text
        if not identity or text.startswith('truong hop'):
            continue
        selected.add(i)
        group = fold(item.get('truong_hop') or '')
        for j in range(i + 1, len(papers)):
            child = papers[j]
            condition = fold(child.get('ten') or '').lstrip('-*• ').startswith('truong hop')
            quantity = any((child.get(k) or 0) > 0 for k in ('so_ban_chinh', 'so_ban_sao'))
            if fold(child.get('truong_hop') or '') != group or quantity or not condition:
                break
            selected.add(j)
    if not selected:
        return proc, []
    view = deepcopy(proc)
    view['ho_so'] = [deepcopy(papers[i]) for i in sorted(selected)]
    return view, sorted(selected)


def _receipt_question(q):
    return bool(re.search(r'\b(?:nhan lai|nhan ket qua|nhan the|nhan giay)\b', q)
                and re.search(r'\b(?:giay to|mang|xuat trinh|doi chieu)\b', q))


def _time_question(q):
    return bool(re.search(r'\b(?:thoi han|thoi gian|bao lau|may ngay|cho doi|bao nhieu ngay)\b', q))


def _other_topic(q):
    return bool(re.search(r'\b(?:phi|le phi|thoi han|thoi gian|bao lau|o dau|co quan nao|dieu kien)\b', q))


def _comparison(q):
    return bool(re.search(r'\b(?:so sanh|khac nhau|doi chieu hai|hai thu tuc)\b', q))


def _qualified_deadlines(proc):
    # Different method-specific deadlines need the full context, not one general excerpt.
    structured={(str((method.get('thoi_han') or {}).get('so')),
                 (method.get('thoi_han') or {}).get('don_vi'))
                for method in proc.get('cach_thuc') or []
                if (method.get('thoi_han') or {}).get('so') is not None}
    if len(structured)>1:
        return []
    result = []
    for line in _paragraphs(proc):
        text = fold(line)
        duration = re.search(r'\d+\s+(?:ngay|gio|thang|nam)\b', text)
        anchored = ('thoi han giai quyet' in text or re.search(
            r'(?:ke tu|tu khi)\s+(?:khi\s+)?nhan du (?:ho so|giay to|tai lieu)', text))
        if duration and anchored:
            result.append(line)
    return result


def _deadline_warnings(proc, paragraphs):
    narrative = fold('\n'.join(paragraphs))
    warnings = []
    for method in proc.get('cach_thuc') or []:
        value = method.get('thoi_han') or {}
        number, unit = value.get('so'), value.get('don_vi')
        if unit not in ('ngay', 'ngay_lam_viec') or not isinstance(number, (int, float)) or not float(number).is_integer():
            continue
        n = str(int(number))
        normalized_unit = 'ngay lam viec' if unit == 'ngay_lam_viec' else 'ngay'
        pattern = r'\b0*' + re.escape(n) + r'\s+' + normalized_unit
        pattern += r'\b' if unit == 'ngay_lam_viec' else r'\b(?! lam viec)'
        if re.search(pattern, narrative):
            continue
        if unit == 'ngay' and re.search(r'\b0*' + re.escape(n) + r'\s+ngay lam viec\b', narrative):
            warning = ('Mục thời hạn tóm tắt ghi ' + n + ' ngày, còn phần trình tự ghi ' + n
                       + ' ngày làm việc. Hai phần dữ liệu chưa nhất quán; cần đối chiếu lại nguồn.')
        else:
            display = 'ngày làm việc' if unit == 'ngay_lam_viec' else 'ngày'
            warning = ('Mục thời hạn tóm tắt ghi ' + n + ' ' + display
                       + ', không khớp các thời hạn trong đoạn trình tự. Cần đối chiếu lại nguồn.')
        if warning not in warnings:
            warnings.append(warning)
    return warnings


def _online_submission(proc):
    lines = _paragraphs(proc)
    starts = [i for i, line in enumerate(lines)
              if re.search(r'\b(?:nop ho so truc tuyen|hinh thuc truc tuyen)\b', fold(line))
              and re.search(r'\b(?:lua chon|neu|nguoi yeu cau|nguoi de nghi)\b', fold(line))]
    if not starts:
        return []
    start = starts[0]
    result = [lines[start]]
    for line in lines[start + 1:]:
        text = fold(line)
        if (line.startswith(('-', '+', '(i)', '(ii)', '(iii)'))
                or re.match(r'^(?:can bo|cong chuc|co quan|buoc\s+\d)', text)):
            break
        result.append(line)
    # An anchor alone is not enough: keep a complete application-instruction block.
    joined = fold(' '.join(result))
    if not all(term in joined for term in ('truc tuyen', 'cung cap thong tin', 'dinh kem')):
        return []
    return result


def is_overview(question):
    q = fold(question)
    return bool(re.search(r'\b(?:nhu the nao|lam sao|quy trinh|trinh tu|cac buoc|toan bo|tong quan)\b', q))


def dossier_overview(question, proc):
    q = _question(question, proc)
    broad = re.search(r'\b(?:thanh phan ho so|ho so (?:gom|can|bao gom)|giay to gi|nhung giay to|chuan bi.*(?:giay to|ho so)|can (?:nhung |cac )?gi)\b', q)
    if not broad or re.search(r'\b(?:le phi|phi|thoi han|thoi gian|dieu kien|ket qua|tuy than|nhan lai|nhan ket qua)\b', q):
        return None
    groups = {}
    for item in proc.get('ho_so') or []:
        text = (item.get('ten') or '').strip()
        group = (item.get('truong_hop') or '').strip(' *:') or 'Thành phần hồ sơ'
        if not text or 'luu y' in fold(group):
            continue
        # Whole first sentences, never character-clipped fragments. The response
        # is explicitly an overview; database detail retains all exceptions/notes.
        sentence = re.split(r'(?<=[.!?])\s+(?=[A-ZÀ-ỸĐ])|\n', text, maxsplit=1)[0]
        groups.setdefault(group, []).append(sentence)
    if not groups:
        return None
    lines = ['Tóm tắt các mục hồ sơ trong dữ liệu nguồn (áp dụng tùy trường hợp):']
    for group, items in groups.items():
        lines.append(group + ':')
        lines.extend('- ' + item for item in items)
    lines.append('Mở Xem chi tiết để đọc đầy đủ số bản, điều kiện, lưu ý và biểu mẫu trước khi chuẩn bị hồ sơ.')
    return _cite('\n'.join(lines), proc, 'source_dossier_overview')


def source_answer(question, proc, core):
    q = _question(question, proc)
    if _comparison(q):
        return None
    # Mixed-topic requests require the normal full-context answer path.
    if re.search(r'\b(?:va|dong thoi)\b', q):
        groups = [bool(re.search(pattern, q)) for pattern in (
            r'\b(?:giay to|ho so|to khai)\b', r'\b(?:phi|le phi)\b',
            r'\b(?:thoi han|thoi gian|bao lau)\b', r'\b(?:o dau|co quan nao)\b',
            r'\b(?:hinh thuc|cach nop)\b', r'\b(?:quy trinh|trinh tu|cac buoc)\b',
            r'\b(?:ket qua|dieu kien)\b', r'\b(?:can cu|van ban phap luat|co so phap ly)\b')]
        if sum(groups) > 1:
            return None

    if re.search(r'\b(?:can cu|van ban phap luat|co so phap ly)\b', q):
        # A list of source references is not a claim about current legal validity.
        if re.search(r'\b(?:con hieu luc|hien hanh|moi nhat|le phi|giay to|thoi han)\b', q):
            return None
        laws = [str(item.get('ma') or '') + ': ' + str(item.get('ten') or '')
                for item in proc.get('can_cu') or [] if item.get('ma') or item.get('ten')]
        if laws:
            return _cite('Căn cứ pháp lý được liệt kê trong dữ liệu nguồn (chưa xác minh hiệu lực hiện tại):\n'
                         + '\n'.join('- ' + law for law in laws), proc, 'source_legal')

    # A generic request for requirements is a source listing, not a personal
    # eligibility judgement. Preserve the complete field, including exceptions.
    if re.fullmatch(r'(?:cac |nhung )?(?:yeu cau(?: va)? )?dieu kien(?: (?:la gi|nhu the nao|gom nhung gi))?[ ?.]*', q):
        conditions = (proc.get('yeu_cau_dieu_kien') or '').strip()
        if conditions:
            return _cite('Yêu cầu, điều kiện theo dữ liệu nguồn:\n' + conditions, proc, 'source_conditions')

    if _receipt_question(q) and not _other_topic(q):
        lines = [line for line in _paragraphs(proc)
                 if re.search(r'\b(?:nhan ket qua|nhan lai|nhan the|nhan giay)\b', fold(line))
                 and re.search(r'\b(?:mang theo|xuat trinh)\b', fold(line))]
        if len(lines) == 1:
            return _cite('Khi đến nhận kết quả, theo nguồn:\n' + lines[0], proc, 'source_receipt')

    view, indices = identity_view(question, proc)
    if indices and not _other_topic(q):
        body = 'Giấy tờ tùy thân và các trường hợp áp dụng theo nguồn:\n' + '\n'.join(
            '- ' + item['ten'].strip() for item in view['ho_so'])
        return _cite(body, proc, 'source_identity')

    overview = dossier_overview(question, proc)
    if overview is not None:
        return overview

    if _time_question(q) and not re.search(r'\b(?:phi|le phi|giay to|ho so gom|thu may|gio lam viec|truc tuyen|truc tiep|buu chinh)\b', q):
        paragraphs = _qualified_deadlines(proc)
        if len(paragraphs) == 1:
            warnings = _deadline_warnings(proc, paragraphs)
            body = 'Theo phần trình tự trong nguồn:\n' + paragraphs[0]
            if warnings:
                body += '\n\nLưu ý về dữ liệu: ' + ' '.join(warnings)
            return _cite(body, proc, 'source_deadline', warnings)

    if ('truc tuyen' in q and re.search(r'\b(?:cac buoc|trinh tu|quy trinh|dien ra|lam sao)\b', q)
            and re.search(r'\bnop (?:ho so|don)\b', q)
            and not re.search(r'\b(?:giay to gi|giay to nao|thanh phan|le phi|bao nhieu|thoi han|thoi gian)\b', q)):
        paragraphs = _online_submission(proc)
        if paragraphs:
            body = 'Các bước nộp hồ sơ trực tuyến theo nguồn:\n' + '\n'.join(paragraphs)
            notes = []
            for method in proc.get('cach_thuc') or []:
                if method.get('hinh_thuc') == 'truc_tuyen':
                    for fee in method.get('le_phi') or []:
                        if fee.get('ghi_chu') and fee['ghi_chu'] not in notes:
                            notes.append(fee['ghi_chu'])
            if notes:
                body += '\n\nGhi chú phí/lệ phí trong nguồn:\n' + '\n'.join(notes)
            return _cite(body, proc, 'source_online_submission')

    if re.search(r'\b(?:phi|le phi)\b', q) and not re.search(
            r'\b(?:truong hop|mien|giam|mot lan|nhieu lan|ho so|giay to|thoi han|thoi gian|doi|cap lai)\b', q):
        fees = [fee for method in proc.get('cach_thuc') or [] for fee in method.get('le_phi') or []]
        if fees and all(not fee.get('mien_phi') and fee.get('so_tien') is not None
                        and fee.get('tien_te') and not fee.get('ghi_chu') for fee in fees):
            values = {(fee['so_tien'], fee['tien_te']) for fee in fees}
            if len(values) == 1:
                amount, currency = next(iter(values))
                return _cite('Lệ phí trong dữ liệu: ' + core.fmt_number(amount) + ' ' + currency + '.', proc, 'source_fee')
    return None


def workflow_fallback(question, answer, proc):
    """Append missing critical source notes to a multi-channel summary."""
    q = _question(question, proc)
    if not re.search(r'\b(?:nhu the nao|the nao|quy trinh|trinh tu|cac buoc|lam sao)\b', q):
        return None
    if 'truc tiep' in q and 'truc tuyen' not in q:
        return None
    lines = _paragraphs(proc)
    text = fold('\n'.join(lines))
    if not all(term in text for term in ('truc tuyen', 'bieu mau', 'xac nhan')):
        return None
    confirmation = [line for line in lines if 'xac nhan' in fold(line)]
    if not any('nguoi yeu cau' in fold(line) and ('trach nhiem' in fold(line) or 'thoi han' in fold(line)) for line in confirmation):
        return None
    raw = fold(answer)
    critical = [line for line in confirmation if 'nguoi yeu cau' in fold(line)
                and ('trach nhiem' in fold(line) or 'thoi han' in fold(line))]
    # Mentioning three keywords does not prove that the condition/time limit
    # survived summarization. Conservatively retain the whole source paragraph.
    important = list(critical)
    important += [line for line in lines if re.search(r'\bhai ben\b.*\bphai\b', fold(line))]
    missing = [line for line in dict.fromkeys(important) if fold(line) not in raw]
    if not missing:
        return None
    body = answer.split('Nguồn:', 1)[0].strip()
    body += '\n\nLưu ý cần giữ theo nguồn:\n' + '\n'.join('- ' + line for line in missing)
    return _cite(body, proc, 'source_workflow_fallback')


def direct_source_pid(question, pids, by_id, chosen=False):
    """Do not bypass source selection when top-k has multiple plausible records."""
    q=fold(question)
    matches=[]
    for pid,proc in by_id.items():
        title=re.sub(r'^thu tuc\s+','',fold(proc['ten']))
        if title and re.search(r'(?<!\w)'+re.escape(title)+r'(?!\w)',q):
            matches.append((len(title),pid,fold(proc['ten'])))
    strongest=[]
    if matches:
        maximum=max(item[0] for item in matches)
        strongest=[item for item in matches if item[0]==maximum]
    if chosen:
        if strongest and all(item[2]!=fold(by_id[pids[0]]['ten']) for item in strongest):
            return None
        return pids[0]
    hits=[item[1] for item in strongest if item[1] in pids]
    if len(hits)==1:return hits[0]
    if not strongest and len(pids)==1:return pids[0]
    return None


def question_view(question, proc):
    """Source-paragraph projection for LLM selection, without character clipping."""
    view,indices=identity_view(question,proc)
    trace={'identity_rows':indices} if indices else {}
    q=_question(question,proc)
    if _comparison(q):return proc,{}
    if _receipt_question(q) and not _other_topic(q):
        paragraphs=[line for line in _paragraphs(proc)
                    if re.search(r'\b(?:nhan ket qua|nhan lai|nhan the|nhan giay)\b',fold(line))
                    and re.search(r'\b(?:mang theo|xuat trinh)\b',fold(line))]
        if len(paragraphs)==1:
            view=deepcopy(proc);view['trinh_tu']=paragraphs;view['ho_so']=[];view['cach_thuc']=[]
            trace={'phase':'receipt'}
    elif (_time_question(q) and not re.search(r'\b(?:phi|le phi|giay to|ho so gom|truc tuyen|truc tiep|buu chinh)\b',q)):
        paragraphs=_qualified_deadlines(proc)
        if len(paragraphs)==1:
            warnings=_deadline_warnings(proc,paragraphs)
            if warnings:
                # Avoid letting a lossy normalized unit override the complete qualified paragraph.
                # Warnings remain in trace and in a returned source excerpt when this source is selected.
                view=deepcopy(proc);view['trinh_tu']=paragraphs;view['cach_thuc']=[]
                trace={'phase':'qualified_deadline','data_warnings':warnings}
    elif ('truc tuyen' in q and re.search(r'\b(?:cac buoc|trinh tu|quy trinh|dien ra|lam sao)\b',q)
          and re.search(r'\bnop (?:ho so|don)\b',q)
          and not re.search(r'\b(?:giay to gi|giay to nao|thanh phan|le phi|bao nhieu|thoi han|thoi gian)\b',q)):
        paragraphs=_online_submission(proc)
        if paragraphs:
            view=deepcopy(proc);view['trinh_tu']=paragraphs;view['ho_so']=[]
            view['cach_thuc']=[deepcopy(item) for item in proc.get('cach_thuc') or [] if item.get('hinh_thuc')=='truc_tuyen']
            trace={'phase':'online_submission'}
    elif re.fullmatch(r'(?:cac |nhung )?(?:yeu cau(?: va)? )?dieu kien(?: (?:la gi|nhu the nao|gom nhung gi))?[ ?.]*', q) and proc.get('yeu_cau_dieu_kien'):
        view=deepcopy(proc);view['ho_so']=[];view['trinh_tu']=[];view['cach_thuc']=[]
        trace={'phase':'conditions'}
    elif re.search(r'\bket qua\b', q) and not re.search(r'\b(?:ho so|giay to|phi|thoi han|quy trinh|trinh tu|dieu kien|nhan ket qua)\b', q) and proc.get('ket_qua'):
        view=deepcopy(proc);view['ho_so']=[];view['trinh_tu']=[];view['cach_thuc']=[];view['yeu_cau_dieu_kien']=''
        trace={'phase':'result'}
    return view,trace
