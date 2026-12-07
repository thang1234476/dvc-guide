"""Conservative catalog routing. Never bypass publication/version scoping."""
import re

from app.services.forms import fold
from app.services.variants import variant_extra

# Topic/question words are not evidence that the user chose a special case.
# E.g. "điều kiện đăng ký thường trú" must not select a separate procedure
# whose long title happens to contain "điều kiện" and "đăng ký thường trú".
_QUERY_WORDS = set(('toi minh muon can nhung gi cac la thi cua ve cho xin hay vui long '
                    'thu tuc ho so giay to chuan bi thanh phan dieu kien yeu cau '
                    'le phi chi phi thoi han thoi gian bao lau ket qua trinh tu '
                    'quy trinh cac buoc nhu the nao huong dan').split())


def comparison(question):
    return bool(re.search(r'\b(?:so sanh|khac nhau|doi chieu|hai thu tuc)\b', fold(question)))


def exact_targets(question, by_id):
    """Only codes/full titles; partial names and qualifiers use normal retrieval."""
    if comparison(question):
        return []
    q = fold(question)
    codes = [pid for pid in by_id if re.search(r'(?<![\w.])' + re.escape(fold(pid)) + r'(?![\w.])', q)]
    hits = []
    for pid, proc in by_id.items():
        title = re.sub(r'^thu tuc\s+', '', fold(proc['ten']))
        if len(title.split()) >= 3 and re.search(r'(?<!\w)' + re.escape(title) + r'(?!\w)', q):
            hits.append((pid, title))
    if not hits:
        return codes
    # Two unrelated explicit names require selection, rather than choosing the
    # longest name. A longer qualified title may subsume a general one.
    strongest = [(pid, title) for pid, title in hits
                 if not any(title != other and title in other for _, other in hits)]
    if codes:
        # A recognized code accompanied by another complete title is a
        # contradictory request. Ask the user instead of silently picking one.
        return list(dict.fromkeys(codes + [pid for pid, _ in strongest]))
    qualifiers = re.findall(r'\b(?:nuoc ngoai|ngoai quoc|bien gioi|luu dong|tre em|chua thanh nien|duoi \d+ tuoi)\b', q)
    if qualifiers and any(any(term not in title for term in qualifiers) for _, title in strongest):
        # A special case can have a completely different procedure title, e.g.
        # residence registration versus a permanent residence card for foreigners.
        return []
    qtokens = set(q.split())
    for pid, _ in strongest:
        for other, proc in by_id.items():
            if other == pid:
                continue
            extra = variant_extra(by_id[pid]['ten'], proc['ten'])
            if extra and (extra & qtokens) - _QUERY_WORDS:
                # E.g. asking about foreign nationals while only the generic
                # marriage title occurs verbatim must not pin the generic case.
                return []
    return [pid for pid, _ in strongest]


def plausible_choices(pids, scores, tau, margin=.03):
    if not pids:
        return []
    top = scores[pids[0]]
    return [pid for pid in pids if scores[pid] >= tau and top - scores[pid] <= margin][:6]
