"""Sequential HTTP evaluation against an ISOLATED instance (never a live catalog).

Reads TTHC_API_KEYS from the process environment; never writes the key.
Keyword checks are regression signals, not an automatic semantic quality score.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
from importlib.metadata import version
import statistics
import threading
import time

import httpx


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--url', default='http://127.0.0.1:8011')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--trace', type=Path)
    parser.add_argument('--server-pid', type=int)
    parser.add_argument('--only', help='Comma-separated case names for a targeted rerun')
    parser.add_argument('--isolated-sync', action='store_true', help='Mutates ONLY a disposable test instance')
    args = parser.parse_args()
    keys = [x.strip() for x in os.environ.get('TTHC_API_KEYS', '').split(',') if x.strip()]
    if not keys:
        raise SystemExit('Thiếu TTHC_API_KEYS trong môi trường; không đưa khóa lên dòng lệnh.')
    root = Path(__file__).resolve().parents[1]
    data = root/'data/clean.json'
    records = {p['ma_thu_tuc']: p for p in json.loads(data.read_text())}
    args.out.mkdir(parents=True, exist_ok=True)
    report = {'model': 'tthc-v3:q8', 'date': time.strftime('%Y-%m-%dT%H:%M:%S%z'),
              'python': platform.python_version(), 'cpu_count': os.cpu_count(),
              'data_sha256': hashlib.sha256(data.read_bytes()).hexdigest(),
              'catalog_count': len(records), 'cases': [], 'sync': [], 'resource_samples': []}
    report['packages'] = {name: version(name) for name in ('torch','transformers','sentence-transformers','faiss-cpu','numpy','underthesea','fastapi','httpx')}
    manifest = Path.home()/'AI-Storage/runtime/tthc-v3/runtime_assets/runtime_manifest.json'
    if manifest.is_file():
        meta = json.loads(manifest.read_text())
        report['runtime'] = {k: meta[k] for k in ('model_tag','model_version','template_sha256')}
        report['training_split_stats'] = meta['data_manifest']['stats']
    report['code_sha256'] = {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest() for p in [root/'app/services/rag_service.py',root/'app/services/retrieval.py',root/'app/services/source_answers.py',root/'app/integrations/v3_runtime.py',root/'app/integrations/ollama/client.py']}
    report['machine'] = {'cpu': next((x.split(':',1)[1].strip() for x in Path('/proc/cpuinfo').read_text().splitlines() if x.startswith('model name')), ''), 'mem_total': next((x for x in Path('/proc/meminfo').read_text().splitlines() if x.startswith('MemTotal:')), '')}
    stop = threading.Event()

    def sample():
        while not stop.wait(2):
            try:
                rss = next(line for line in Path(f'/proc/{args.server_pid}/status').read_text().splitlines() if line.startswith('VmRSS:'))
                report['resource_samples'].append({'at': time.time(), 'server_rss_kib': int(rss.split()[1])})
            except (OSError, StopIteration):
                pass

    if args.server_pid:
        threading.Thread(target=sample, daemon=True).start()

    def save():
        (args.out/'results.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))

    client = httpx.Client(base_url=args.url, headers={'X-API-Key': keys[0]}, timeout=1000, trust_env=False)
    print('Kết quả:', args.out/'results.json', flush=True)
    started = time.perf_counter()
    for attempt in range(1800):
        try:
            health = client.get('/api/v1/health', timeout=3)
            if health.status_code == 200:
                report['health'] = health.json(); break
        except httpx.HTTPError:
            pass
        if attempt % 30 == 0:
            print('Đang chờ RAG khởi động…', flush=True)
        time.sleep(2)
    else:
        raise SystemExit('AI-service chưa khởi động xong.')
    report['ready_wait_s'] = round(time.perf_counter()-started, 3)
    save()

    def run(name, question, code=None, wanted=(), forbidden=(), **extra):
        if args.only and name not in args.only.split(','):
            return {}
        body = {'question': question, **extra}
        if code:
            body['procedure_id'] = code
        print('Đang thử:', name, flush=True)
        t = time.perf_counter()
        try:
            response = client.post('/api/v1/rag/query', json=body)
            payload = response.json()
            case = {'name': name, 'request': body, 'http_status': response.status_code,
                    'wall_s': round(time.perf_counter()-t, 3), 'response': payload}
            text = payload.get('answer', '').lower()
            case['checks'] = {'http_200': response.status_code == 200,
                              'expected_source': code in payload.get('source_codes', []) if code else None,
                              'required_text': {term: term.lower() in text for term in wanted},
                              'forbidden_text_absent': {term: term.lower() not in text for term in forbidden}}
            if args.trace and args.trace.exists():
                logs = args.trace.read_text().splitlines()
                if logs:
                    trace = json.loads(logs[-1])
                    if trace.get('question') == question:
                        case['trace'] = trace
        except (httpx.HTTPError, ValueError) as error:
            case = {'name': name, 'request': body, 'error': type(error).__name__,
                    'wall_s': round(time.perf_counter()-t, 3)}
        report['cases'].append(case); save()
        print(name, case.get('http_status'), case['wall_s'], payload.get('flow') if 'http_status' in case else 'error', flush=True)
        return case

    run('identity_pinned', 'Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?', '1.000894',
        wanted=('không khai thác được', 'không phải tải lên'), forbidden=('Tờ khai đăng ký kết hôn theo mẫu',))
    run('workflow_pinned', 'Tôi muốn đăng ký kết hôn thì như thế nào?', '1.000894',
        wanted=('xác nhận', 'biểu mẫu', 'tối đa một ngày', 'hai bên'))
    run('unknown_time', 'Tổng thời hạn giải quyết đăng ký kết hôn là bao nhiêu ngày làm việc?', '1.000894')
    run('receipt_pinned', 'Khi đến nhận lại thẻ mới cần mang giấy tờ gì để đối chiếu?', '2.000460',
        wanted=('giấy hẹn', 'biên lai'), forbidden=('NA13', '02 ảnh'))
    run('deadline_pinned', 'Thời gian giải quyết là bao nhiêu ngày làm việc?', '2.000540',
        wanted=('05 ngày làm việc', '10 ngày làm việc', 'xác minh', 'chưa nhất quán'))
    run('online_pinned', 'Các bước nộp hồ sơ trực tuyến diễn ra như thế nào?', '1.000110',
        wanted=('đính kèm', 'trực tuyến'), forbidden=('Cán bộ tiếp nhận',))
    run('forms_pinned', 'Cho tôi xin mẫu tờ khai', '2.000712')
    run('result_model', 'Thủ tục đăng ký kết hôn có kết quả là gì?', '1.000894', wanted=('Giấy chứng nhận kết hôn',))
    run('identity_unpinned', 'Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?',
        wanted=('giấy tờ',))
    run('workflow_unpinned', 'Tôi muốn đăng ký kết hôn thì như thế nào?',
        wanted=('xác nhận', 'biểu mẫu', 'tối đa một ngày'))
    run('deadline_unpinned', 'Đăng ký lại việc nuôi con nuôi cho công dân Việt Nam cư trú ở nước ngoài được giải quyết trong bao lâu?')
    run('heldout_licence_result', 'Thủ tục cấp giấy phép lái xe có kết quả là gì?', '3.000346', wanted=('Giấy phép lái xe',))
    run('heldout_residence_result', 'Thủ tục cấp thẻ tạm trú tại Cục Quản lý xuất nhập cảnh có kết quả là gì?', '1.003358', wanted=('Thẻ tạm trú',))
    run('legal_basis', 'Thủ tục đăng ký kết hôn căn cứ vào những văn bản pháp luật nào?', '1.000894')
    run('full_dossier', 'Đăng ký kết hôn cần chuẩn bị toàn bộ những giấy tờ gì?', '1.000894')
    run('outside_catalog', 'Dự báo thời tiết ngày mai ở sao Hỏa như thế nào?')
    run('followup', 'Còn giấy tờ tùy thân thì sao?', history=[
        {'role': 'user', 'content': 'Tôi muốn đăng ký kết hôn.'},
        {'role': 'assistant', 'content': 'Hướng dẫn đăng ký kết hôn.', 'sources': ['1.000894']}],
        wanted=('không khai thác được',))
    run('empty_scope', 'Đăng ký kết hôn cần giấy tờ gì?', allowed_procedures=[])

    if args.isolated_sync:
        # IDs are reserved for this disposable instance; original file stays untouched.
        proc = {'schema_version':'1.0','linh_vuc':[],'co_quan':{},'trinh_tu':[],
                'ho_so':[],'can_cu':[],'ket_qua':[]}
        code, pid = 'EVAL-V3-ONLY', 900000001
        proc['ma_thu_tuc'] = code
        proc['ten'] = 'Thủ tục kiểm thử đồng bộ riêng'
        proc['cach_thuc'] = [{'hinh_thuc': 'truc_tiep', 'thoi_han': {},
                             'le_phi': [{'so_tien':137000,'tien_te':'VND','mien_phi':False}]}]
        def sync(version, active=True, expected_status=200):
            body = {'version':version, 'code':code, 'active':active, 'procedure':proc if active else None}
            t = time.perf_counter()
            response = client.put(f'/api/v1/rag/procedures/{pid}', json=body)
            record = {'version':version, 'active':active, 'wall_s':round(time.perf_counter()-t,3),
                      'http_status':response.status_code, 'expected_status':expected_status, 'response':response.json()}
            report['sync'].append(record); save(); print('sync',record,flush=True)
        sync(1)
        run('synced_fee_137000', 'Lệ phí là bao nhiêu?', code, wanted=('137000 VND',),
            allowed_procedures=[{'procedure_id':pid,'code':code,'version':1}])
        sync(1)  # Exact duplicate.
        proc['cach_thuc'][0]['le_phi'][0]['so_tien'] = 999000
        sync(1, expected_status=409)
        run('conflicting_revision_keeps_fee', 'Lệ phí là bao nhiêu?', code, wanted=('137000 VND',), forbidden=('999000',))
        proc['cach_thuc'][0]['le_phi'][0]['so_tien'] = 249000
        sync(2)
        run('synced_fee_249000', 'Lệ phí là bao nhiêu?', code, wanted=('249000 VND',), forbidden=('137000',))
        run('synced_fee_model', 'Lệ phí và hình thức nộp của thủ tục này là gì?', code, wanted=('249000', 'trực tiếp'), forbidden=('137000',))
        run('backend_sources_contract', 'Lệ phí là bao nhiêu?', wanted=('249000 VND',),
            sources=[{'procedure_id':pid,'version':2,'code':code,'title':proc['ten'],'content':'Bản cũ: 9 VND.'}],
            allowed_procedures=[{'procedure_id':pid,'code':code,'version':2}])
        sync(3, False)
        sync(2)  # Stale retry must not resurrect the source.
        run('deleted_source', 'Lệ phí là bao nhiêu?', code)

    stop.set(); client.close()
    good = [c['wall_s'] for c in report['cases'] if c.get('http_status') == 200]
    report['summary'] = {'requests':len(report['cases']), 'http_200':len(good),
                         'median_wall_s': statistics.median(good) if good else None,
                         'max_wall_s': max(good) if good else None,
                         'note':'Small sequential regression set. Not a load test or semantic accuracy estimate.'}
    save(); print('Hoàn tất:', report['summary'], flush=True)


if __name__ == '__main__':
    main()
