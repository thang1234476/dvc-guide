"""Sequential acceptance checks; source routing by default, optional real generation.

Use a disposable AI-service with its own snapshot/cache. API keys stay in env.
Keyword checks are regression signals, not a general accuracy score.
"""
import argparse
import json
import os
from pathlib import Path
import threading
import time
import httpx


def memory():
    values = {line.split(':')[0]: int(line.split()[1]) for line in Path('/proc/meminfo').read_text().splitlines() if len(line.split()) > 1 and line.split()[1].isdigit()}
    return {'available_kib': values['MemAvailable'], 'swap_used_kib': values['SwapTotal'] - values['SwapFree']}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--url', default='http://127.0.0.1:8011')
    parser.add_argument('--snapshot', type=Path, required=True)
    parser.add_argument('--trace', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--with-model', action='store_true')
    parser.add_argument('--only', help='Comma-separated case names; updates those cases in an existing report')
    args = parser.parse_args()
    key = next((k.strip() for k in os.environ.get('TTHC_API_KEYS', '').split(',') if k.strip()), None)
    if not key: raise SystemExit('Set TTHC_API_KEYS in environment; do not put keys on the command line.')
    records = {p['ma_thu_tuc']: p for p in json.loads(args.snapshot.read_text())['procedures']}
    allowed = [{'procedure_id': p['_sync']['procedure_id'], 'code': code, 'version': p['_sync']['version']}
               for code, p in records.items() if '_sync' in p]
    report = {'date': time.strftime('%Y-%m-%dT%H:%M:%S%z'), 'catalog_count': len(records), 'cases': [], 'memory_samples': []}
    selected = set(args.only.split(',')) if args.only else None
    if selected and args.out.is_file():
        report = json.loads(args.out.read_text())
        report['cases'] = [c for c in report['cases'] if c['name'] not in selected]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    def save(): args.out.write_text(json.dumps(report, ensure_ascii=False, indent=2))
    client = httpx.Client(base_url=args.url, headers={'X-API-Key': key}, timeout=480, trust_env=False)
    stop = threading.Event()
    def sample():
        while not stop.wait(2): report['memory_samples'].append({'at': time.time(), **memory()})
    threading.Thread(target=sample, daemon=True).start()
    def run(name, question, *, code=None, expected=None, history=None, forms_cache=False, model=False, forbidden=(), wanted=()):
        if selected and name not in selected: return
        if model:
            try:
                models = httpx.get(os.environ.get('OLLAMA_BASE_URL', 'http://127.0.0.1:11434').rstrip('/') + '/api/ps', timeout=3, trust_env=False).json().get('models', [])
            except (httpx.HTTPError, ValueError): models = []
            reserve = 1536 * 1024 if any(m.get('name') == 'tthc-v3:q8' for m in models) else 5 * 1024**2
            if memory()['available_kib'] < reserve:
                report['cases'].append({'name': name, 'skipped': 'Insufficient available memory for a controlled model test'}); save(); return
        body = {'question': question, 'allowed_procedures': allowed}
        if code: body['procedure_id'] = code
        if history: body['history'] = history
        started = time.perf_counter(); print('Running:', name, flush=True)
        response = client.post('/api/v1/rag/query', json=body); payload = response.json()
        trace = {}
        for line in reversed(args.trace.read_text().splitlines()):
            row = json.loads(line)
            if row.get('question') == question: trace = row; break
        text = payload.get('answer', '')
        checks = {'http_200': response.status_code == 200,
                  'no_forbidden_text': all(t not in text for t in forbidden),
                  'required_text': all(t in text for t in wanted)}
        if expected: checks['source'] = payload.get('source_codes') == [expected]
        if not model: checks['no_generation'] = not trace.get('generation')
        if forms_cache: checks['cache_hit'] = any(x.get('cache_hit') for x in trace.get('retrieval', []))
        if model: checks['complete_generation'] = bool(trace.get('generation')) and all(g.get('done_reason') != 'length' for g in trace['generation'])
        if name == 'conditions': checks['full_conditions'] = (records['1.116788'].get('yeu_cau_dieu_kien') or '').strip() in text
        if name == 'excluded': checks['excluded'] = payload.get('source_codes') == [] and payload.get('status') == 'no_info'
        # Keep timing/token/routing evidence, not raw prompts or user credentials.
        safe_trace = {k: trace[k] for k in ['request_id','flow','error_type','latency_ms','routing','prompt_meta','generation','generation_context','retrieval','selected_codes','catalog_scope'] if k in trace}
        case = {'name': name, 'request': {k:v for k,v in body.items() if k != 'allowed_procedures'},
                'http': response.status_code, 'wall_s': round(time.perf_counter()-started,3), 'response': payload,
                'checks': checks, 'passed': all(checks.values()), 'trace': safe_trace}
        report['cases'].append(case); save(); print(name, case['wall_s'], payload.get('flow'), case['passed'], flush=True)
    try:
        report['health'] = client.get('/api/v1/health').json(); save()
        run('original_failed_question', 'tôi muốn đăng ký kết hôn thì cần những gì?', expected='1.000894', wanted=('Tóm tắt','Tờ khai'))
        run('same_question_repeat', 'tôi muốn đăng ký kết hôn thì cần những gì?', expected='1.000894')
        run('identity', 'Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?', expected='1.000894', wanted=('không khai thác được','không phải tải lên'), forbidden=('Tờ khai đăng ký kết hôn theo mẫu',))
        run('conditions', 'Điều kiện đăng ký thường trú', expected='1.116788')
        run('followup', 'Còn giấy tờ tùy thân thì sao?', expected='1.000894', history=[{'role':'user','content':'Đăng ký kết hôn cần giấy tờ gì?'},{'role':'assistant','content':'Xem hồ sơ theo thủ tục.','sources':['1.000894']}])
        run('excluded', 'Cần giấy tờ gì?', code='NOT-PUBLISHED')
        form_q = 'Cho tôi xin mẫu khai sinh'
        run('form_retrieval_cold', form_q)
        run('form_retrieval_cached', form_q, forms_cache=True)
        if args.with_model:
            run('model_result', 'Kết quả của thủ tục đăng ký kết hôn là gì?', code='1.000894', expected='1.000894', model=True, wanted=('Giấy chứng nhận kết hôn',))
            run('model_fee_modes', 'Lệ phí và hình thức nộp của thủ tục đăng ký kết hôn là gì?', code='1.000894', expected='1.000894', model=True)
    finally:
        stop.set(); report['memory_final'] = memory(); save(); client.close()
    print('Result:', args.out, flush=True)
    if any(not c.get('passed', False) for c in report['cases'] if 'skipped' not in c): raise SystemExit(1)


if __name__ == '__main__': main()
