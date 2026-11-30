# Hướng dẫn cài model và AI-service DVC trên máy mới

Tài liệu bàn giao cho thành viên pull dự án từ Git và nhận riêng CSDL/model. Phiên bản hướng dẫn: **30/11/2026**, model **`tthc-v3:q8`**, runtime **`tthc-v3.2`**.

Luồng cần chạy:

```text
Flutter / admin → Spring Boot → AI-service FastAPI → Ollama → model v3
                                      ↓
                            BGE-M3 + reranker + RAG
```

**Pull Git và import CSDL chưa đủ để chạy AI.** Máy chạy AI còn cần GGUF, runtime xuất cùng model, thư viện Python và các model truy xuất. Người chỉ làm backend/admin có thể chưa cài AI local.

## 1. Chọn cách cài trên Windows hoặc Ubuntu

| Máy đang dùng | Cách theo tài liệu |
|---|---|
| Windows | Cài Ubuntu trong WSL2, sau đó cài cả Ollama và AI-service bên trong Ubuntu đó |
| Ubuntu | Bỏ bước WSL, thực hiện từ mục 4 |
| Chỉ muốn cài Ollama trực tiếp trên Windows | Xem mục 14; chưa phải quy trình AI-service Windows native hoàn chỉnh |

Các lệnh Linux phía dưới chạy trong **Terminal Ubuntu**, không dán vào PowerShell hay CMD. `$HOME` là thư mục của người dùng Ubuntu hiện tại, không phải `/home/thawn` cố định.

Phần dự án đã được thử trên Ubuntu với Python 3.12.3. Quy trình WSL2 dưới đây dựa trên tài liệu chính thức và cấu trúc code hiện tại, **chưa được chạy kiểm chứng trên một máy Windows mới**. Không mặc định Python/FAISS cài trực tiếp trên Windows sẽ giống môi trường Linux.

## 2. Các file người bàn giao cần gửi

### 2.1. Mã nguồn trên Git

Phải có bản code đã tích hợp v3, tối thiểu gồm:

```text
ai-service/
  app/integrations/v3_runtime.py
  app/integrations/ollama/client.py
  app/services/rag_service.py
  app/services/source_answers.py
  data/clean.json
  data/gate.json
  requirements.txt
  requirements-v3.txt
  scripts/run-ai-v3.sh
  scripts/prepare-rag-cache.py
```

Nếu thiếu các file mới, kiểm tra người bàn giao đã add/commit/push đầy đủ và người nhận đang pull đúng nhánh. Các thay đổi chưa commit trên laptop người viết sẽ không tự có trên máy người nhận.

### 2.2. Gói model gửi riêng

Nhận đủ bốn file trong cùng một thư mục:

```text
model_v3_q8.gguf
Modelfile.tthc-v3
export_info.json
runtime_assets_v3.zip
```

GGUF bản q8 hiện khoảng 4,5 GB. Cần thêm dung lượng cho kho model Ollama, môi trường Python và model BGE/reranker; không tính dung lượng cài đặt chỉ bằng kích thước GGUF.

Không cần nhận môi trường `venv` đã cài trên máy khác: tạo lại môi trường của máy mình. Không dùng `.venv` Windows trong Ubuntu/WSL hoặc ngược lại.

### 2.3. Dữ liệu và cache

- CSDL SQL được gửi và import riêng cho Spring Boot; AI-service không trực tiếp đọc tài khoản MySQL để hỏi đáp.
- `clean.json` và `gate.json` đúng phiên bản phải có trong mã nguồn AI-service.
- Cache vector/token và cache Hugging Face có thể gửi thêm để giảm thời gian tải/tính lại. Chỉ dùng cache từ cùng model truy xuất, phiên bản code và dữ liệu tương ứng.
- Nếu nhận cache Hugging Face, giữ đầy đủ blobs, snapshots và liên kết file; cách đơn giản hơn cho lần đầu là để thư viện tải model từ Internet.
- Không lấy `runtime/rag-state.json` của máy khác làm dữ liệu chính mới nếu chưa đối chiếu với CSDL. Sau import database, đồng bộ lại từ backend như mục 12.

## 3. Windows: cài Ubuntu WSL2

Mở **PowerShell bằng Run as administrator**:

```powershell
wsl --list --online
wsl --install -d Ubuntu-24.04
```

Khởi động lại Windows nếu được yêu cầu. Mở ứng dụng Ubuntu và tạo tên người dùng/mật khẩu Linux. Nếu danh sách không có tên distribution trên, dùng tên Ubuntu phù hợp được lệnh `--list --online` hiển thị; hướng dẫn Python bên dưới dùng Ubuntu 24.04/Python 3.12.

Kiểm tra trong PowerShell:

```powershell
wsl --list --verbose
```

Distribution dùng cho dự án phải ở **VERSION 2**. Nếu đang là 1, chuyển đúng tên distribution:

```powershell
wsl --set-version Ubuntu-24.04 2
```

Tham khảo [hướng dẫn cài WSL của Microsoft](https://learn.microsoft.com/en-us/windows/wsl/install).

Trong Terminal Ubuntu, kiểm tra tài nguyên thực sự được cấp:

```bash
free -h
nproc
```

RAM Windows có không đồng nghĩa toàn bộ RAM đó đã được cấp cho WSL. Nếu giới hạn quá thấp, tham khảo cấu hình `%UserProfile%\.wslconfig` trong [tài liệu tài nguyên WSL](https://learn.microsoft.com/en-us/windows/wsl/wsl-config). Chọn mức cấp theo máy thật, chừa tài nguyên cho Windows; không sao chép một mức RAM lớn hơn máy đang có. Thay đổi cấu hình nên thực hiện trước khi chạy các dịch vụ.

Model, BGE-M3 và reranker đều dùng bộ nhớ. Máy Ubuntu khoảng 14 GiB RAM đã chạy được nhưng có câu chờ hàng phút và sử dụng swap; đây không phải cam kết máy Windows 16 GB sẽ chạy mượt.

## 4. Chuẩn bị Ubuntu và lấy mã nguồn

Các bước tiếp theo thực hiện trong **Ubuntu thật hoặc Ubuntu WSL2**.

```bash
sudo apt update
sudo apt install -y python3.12 python3.12-venv python3-pip git curl unzip build-essential
python3.12 --version
```

Tạo thư mục và clone dự án. Thay `URL_GIT_CUA_NHOM` bằng URL Git thực tế:

```bash
mkdir -p "$HOME/worksapce"
git clone "URL_GIT_CUA_NHOM" "$HOME/worksapce/DVC"
cd "$HOME/worksapce/DVC"
git status
```

Nếu đã clone, chuyển vào repository hiện có và pull theo nhánh của nhóm; không clone chồng hoặc reset các thay đổi đang làm.

Tài liệu dùng đường dẫn `$HOME/worksapce/DVC` để thống nhất với dự án. Nếu chọn đường dẫn khác, thay đúng đường dẫn ở các bước cấu hình bên dưới.

## 5. Đặt file model và giải nén runtime

Tạo thư mục:

```bash
mkdir -p "$HOME/AI-Storage/models/gguf/v3"
mkdir -p "$HOME/AI-Storage/runtime/tthc-v3"
```

Chép bốn file ở mục 2 vào `$HOME/AI-Storage/models/gguf/v3`.

Ví dụ nếu file đang ở `C:\Users\TEN_WINDOWS\Downloads\dvc-ai-v3`, trong Ubuntu WSL dùng lệnh sau, thay đúng `TEN_WINDOWS`:

```bash
cp -r "/mnt/c/Users/TEN_WINDOWS/Downloads/dvc-ai-v3/." "$HOME/AI-Storage/models/gguf/v3/"
```

Kiểm tra SHA-256 trước khi nạp model:

```bash
cd "$HOME/AI-Storage/models/gguf/v3"
python3.12 - <<'PY'
import hashlib
import json
from pathlib import Path

info = json.loads(Path('export_info.json').read_text(encoding='utf-8'))
expected = info['gguf_sha256']
digest = hashlib.sha256()
with Path('model_v3_q8.gguf').open('rb') as stream:
    for block in iter(lambda: stream.read(8 * 1024**2), b''):
        digest.update(block)
if digest.hexdigest() != expected:
    raise SystemExit('GGUF không khớp SHA-256. Kiểm tra hoặc chép lại file trước khi tiếp tục.')
print('OK: SHA-256 GGUF khớp export_info.json')
PY
```

Giải nén:

```bash
python3.12 -m zipfile -e runtime_assets_v3.zip "$HOME/AI-Storage/runtime/tthc-v3"
ls "$HOME/AI-Storage/runtime/tthc-v3/runtime_assets"
```

Cấu trúc đúng:

```text
$HOME/AI-Storage/runtime/tthc-v3/runtime_assets/
  runtime_assets.py
  model_core.py
  guard_v3.py
  catalog_sync.py
  runtime_manifest.json
  smoke_ollama_v3.py
  tokenizer/
    tokenizer.json
    tokenizer_config.json
    chat_template.jinja
```

Không sửa renderer, guard hoặc tokenizer trong gói xuất để bỏ qua kiểm tra hash. Chỉ thay tên model/biến môi trường rồi giữ prompt v2 không phải cách tích hợp v3 đúng.

## 6. Cài Ollama bên trong Ubuntu

Trong phương án chính, **cài Ollama trong cùng Ubuntu/WSL với AI-service**, không cần cài thêm bản Ollama Windows.

Theo [hướng dẫn Ollama Linux](https://docs.ollama.com/linux):

```bash
curl -fsSL https://ollama.com/install.sh | sh
ollama --version
```

Kiểm tra API:

```bash
curl --fail --max-time 5 http://127.0.0.1:11434/api/tags
```

Nếu API đã trả JSON, Ollama đang chạy và không cần mở thêm một tiến trình `serve`. Nếu chưa chạy, mở **Terminal 1**:

```bash
export OLLAMA_MAX_LOADED_MODELS=1
export OLLAMA_NUM_PARALLEL=1
ollama serve
```

Giữ Terminal 1 mở. Hai biến này áp dụng cho tiến trình được khởi động từ terminal đó; chúng không tự sửa cấu hình một service Ollama đã chạy trước đó. Nếu đang dùng systemd service thì quản lý service theo tài liệu Ollama, không mở hai tiến trình tranh cổng 11434.

## 7. Nhập model v3 vào Ollama

Mở **Terminal 2** trong cùng Ubuntu:

```bash
cd "$HOME/AI-Storage/models/gguf/v3"
ollama create tthc-v3:q8 -f Modelfile.tthc-v3
ollama list
```

Kết quả phải có tag `tthc-v3:q8`. Đây là model tùy chỉnh của nhóm; không dùng `ollama pull tthc-v3:q8` thay cho bước nhập GGUF khi model chưa được phát hành trên registry.

Dòng `FROM` trong Modelfile phải trỏ đúng file, ví dụ `FROM ./model_v3_q8.gguf`. Nếu còn đường dẫn tuyệt đối `/home/thawn/...`, chỉ sửa đường dẫn file cho phù hợp máy nhận, giữ các thiết lập/template khác. Xem [cách nhập GGUF](https://docs.ollama.com/import) và [quy tắc Modelfile](https://docs.ollama.com/modelfile).

Kiểm tra nạp và sinh tối thiểu:

```bash
curl --fail-with-body --max-time 180 http://127.0.0.1:11434/api/chat \
  -H 'Content-Type: application/json' \
  -d '{"model":"tthc-v3:q8","messages":[{"role":"user","content":"Chỉ trả lời một từ: OK"}],"think":false,"stream":false,"options":{"temperature":0,"num_ctx":8192,"num_predict":8}}'
```

Đọc `message.content` và `done_reason`. Kết quả `OK` chỉ chứng minh model nạp và sinh được; chưa kiểm tra RAG, dữ liệu MySQL hoặc chất lượng hướng dẫn thủ tục.

## 8. Cài môi trường Python của AI-service

Trong Ubuntu:

```bash
cd "$HOME/worksapce/DVC/ai-service"
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
```

Với máy chạy CPU, cài PyTorch CPU trước để tránh tải bản CUDA không cần thiết:

```bash
python -m pip install torch --index-url https://download.pytorch.org/whl/cpu
python -m pip install -r requirements-v3.txt
python -m pip check
```

Máy cần Internet để tải package và model truy xuất nếu chưa có cache. Nếu dùng GPU, chọn bản PyTorch phù hợp theo [trình chọn cài đặt PyTorch chính thức](https://pytorch.org/get-started/locally/); hướng dẫn CPU này không phải cấu hình GPU đã được kiểm thử.

`requirements-v3.txt` đã bao gồm `requirements.txt` và transformers cho runtime. Không cần cài thêm một server Qdrant hay `ollama pull nomic-embed-text`: retriever hiện dùng BGE-M3 và BGE reranker qua Python.

Kiểm tra import mà chưa dựng chỉ mục:

```bash
python - <<'PY'
import sys
import torch
import faiss
import fastapi
import sentence_transformers
import transformers
import underthesea

print('Python:', sys.version.split()[0])
print('Torch:', torch.__version__)
print('Transformers:', transformers.__version__)
print('FastAPI:', fastapi.__version__)
print('OK: các thư viện AI import được')
PY
```

Môi trường đã đo trên laptop có torch 2.15.0+cpu, transformers 5.23.0, sentence-transformers 6.3.0, faiss-cpu 1.16.0, NumPy 2.5.5 và underthesea 9.5.0. Phiên bản thực cài có thể khác pin cũ ở phần FastAPI; đọc [báo cáo môi trường thực nghiệm](/home/thawn/worksapce/DVC/docs/ai-v3-evaluation-20261130.md).

Quy trình cài lại hoàn toàn từ môi trường trống chưa được kiểm chứng trong đợt đo đó. Nếu pip báo không có bản phân phối hoặc xung đột, lưu lỗi và đối chiếu Python/OS/phiên bản gói với người bàn giao; không bỏ pin hàng loạt rồi coi như đã tái tạo đúng môi trường. Cần `pip check` thành công và thử lại API trên máy nhận.

## 9. Tạo cấu hình cho máy mới

Launcher mặc định tìm Python ở `~/tthc/venv/bin/python`, còn hướng dẫn này vừa tạo `.venv` trong dự án. Vì vậy **phải cấu hình `DVC_AI_PYTHON`** như bên dưới.

Đoạn sau dành cho máy mới chưa có hai file cấu hình. Nếu đã có, nó sẽ dừng để tránh ghi đè. Khi đó mở file hiện có và cập nhật các biến tương ứng.

```bash
python3.12 - <<'PY'
from pathlib import Path
import secrets

directory = Path.home() / '.config/tthc'
directory.mkdir(parents=True, exist_ok=True)
env_file = directory / 'env.sh'
key_file = directory / 'dvc-keys.env'
if env_file.exists() or key_file.exists():
    raise SystemExit('Đã có cấu hình. Hãy mở file hiện có để cập nhật, không ghi đè tự động.')

config = '''export DVC_AI_PYTHON="$HOME/worksapce/DVC/ai-service/.venv/bin/python"
export OLLAMA_BASE_URL="http://127.0.0.1:11434"
export TTHC_RUNTIME_ASSETS="$HOME/AI-Storage/runtime/tthc-v3/runtime_assets"
export HF_HOME="$HOME/AI-Storage/cache/huggingface"
export TORCH_HOME="$HOME/AI-Storage/cache/torch"
export TTHC_NUM_CTX=8192
export TTHC_NUM_PREDICT=900
export DVC_AI_TIMEOUT_SECONDS=900
export DVC_AI_THREADS=8
export TTHC_TRACE_CONTEXT=0
'''
with env_file.open('x', encoding='utf-8') as file:
    file.write(config)
with key_file.open('x', encoding='utf-8') as file:
    file.write('export TTHC_API_KEYS=' + secrets.token_hex(32) + '\n')
env_file.chmod(0o600)
key_file.chmod(0o600)
print('Đã tạo env.sh và dvc-keys.env; khóa không được in ra terminal.')
PY
```

Điều chỉnh `DVC_AI_THREADS` nếu máy ít lõi, chẳng hạn 2 hoặc 4. Số luồng CPU không phải số worker: API vẫn chạy **một worker** để giữ chỉ mục nhất quán.

Kiểm tra Python và runtime, chưa nạp BGE/reranker:

```bash
source "$HOME/.config/tthc/env.sh"
cd "$HOME/worksapce/DVC/ai-service"
"$DVC_AI_PYTHON" - <<'PY'
import os
from app.integrations.v3_runtime import V3Runtime

runtime = V3Runtime(os.environ['TTHC_RUNTIME_ASSETS'], 'tthc-v3:q8')
print('OK: runtime', runtime.version, 'khớp hash và template')
PY
```

Khóa trong `dvc-keys.env` là khóa nội bộ giữa backend và AI-service, không phải khóa tài khoản Ollama/cloud. Tạo khóa riêng cho môi trường mới; không commit file này hay đưa khóa vào React/Flutter.

## 10. Tải model truy xuất và chuẩn bị cache RAG

```bash
source "$HOME/.config/tthc/env.sh"
cd "$HOME/worksapce/DVC/ai-service"
"$DVC_AI_PYTHON" scripts/prepare-rag-cache.py --threads 8
```

Máy ít lõi có thể thay `8` bằng `2` hoặc `4`. Lệnh dùng:

- `BAAI/bge-m3`: embedding.
- `BAAI/bge-reranker-v2-m3`: xếp hạng lại.
- `data/clean.json` và `data/gate.json` trong AI-service.
- Cache vector/token trong `ai-service/cache` theo mặc định.

Model truy xuất được tải về cache Hugging Face nếu chưa có. Không đặt `HF_HUB_OFFLINE=1` khi máy mới chưa tải đủ chúng. Nếu người bàn giao đã gửi cache đúng phiên bản, chép đúng vị trí rồi có thể kiểm thử chế độ offline.

Lần tính vector đầu tiên có thể lâu. Đợt đo trên laptop mất khoảng 14 phút chỉ để bổ sung 1.415 đoạn còn thiếu, không phải dựng từ cache trống. Chờ thông báo `Cache sẵn sàng`; không chạy API đồng thời ghi cùng thư mục cache.

Lệnh không sửa database hoặc file nguồn. Nó cũng không đồng bộ lại CSDL vừa import; việc đó ở mục 12.

## 11. Khởi động AI-service và thử HTTP

### Terminal 1: Ollama

Giữ Ollama ở mục 6 chạy. Nếu dùng service và API cổng 11434 đã hoạt động thì không cần terminal giữ `serve`.

### Terminal 2: AI-service

```bash
cd "$HOME/worksapce/DVC/ai-service"
bash scripts/run-ai-v3.sh
```

Script tự đọc `~/.config/tthc/env.sh`, `dvc-keys.env`, đặt lại `TTHC_ROOT` về đúng AI-service và dùng model `tthc-v3:q8`. Việc đặt lại này tránh biến môi trường cũ trỏ về một thư mục dữ liệu khác.

Giữ Terminal 2 mở, chờ Uvicorn khởi động xong. API mặc định ở `http://127.0.0.1:8000`, Swagger ở `http://127.0.0.1:8000/docs`.

### Terminal 3: kiểm tra health

```bash
curl --fail --max-time 10 http://127.0.0.1:8000/api/v1/health
```

Cần thấy `rag_enabled: true`, `model: "tthc-v3:q8"`, `prompt_version: "tthc-v3.2"`, `ollama: true`, `model_available: true`. Với bộ dữ liệu nền hiện tại và chưa đổi nguồn, số thủ tục là 198; sau quản trị số lượng có thể khác.

### Thử câu hỏi có chọn mã

Lệnh dưới đọc khóa từ biến môi trường, không ghi khóa trực tiếp trong lệnh HTTP:

```bash
source "$HOME/.config/tthc/env.sh"
source "$HOME/.config/tthc/dvc-keys.env"
"$DVC_AI_PYTHON" - <<'PY'
import json
import os
import urllib.request
import urllib.error

body = {
    'question': 'Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?',
    'procedure_id': '1.000894',
}
request = urllib.request.Request(
    'http://127.0.0.1:8000/api/v1/rag/query',
    data=json.dumps(body, ensure_ascii=False).encode('utf-8'),
    headers={
        'Content-Type': 'application/json',
        'X-API-Key': os.environ['TTHC_API_KEYS'].split(',')[0].strip(),
    },
    method='POST',
)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
try:
    with opener.open(request, timeout=900) as response:
        print(json.dumps(json.load(response), ensure_ascii=False, indent=2))
except urllib.error.HTTPError as error:
    print('HTTP', error.code)
    print(error.read().decode('utf-8'))
PY
```

Kết quả mong đợi với dữ liệu hiện tại: có `source_codes: ["1.000894"]`, câu trả lời giữ điều kiện tra cứu dữ liệu/không khai thác được/không phải tải lên khi đã tự điền. Ca này thường đi `flow=source_identity`, tức trích nguồn trực tiếp, chưa chứng minh model sinh trả lời đúng mọi câu.

Thử thêm hai trường hợp bằng cách thay `body` trong đoạn trên:

```python
# Kiểm tra RAG tự tìm; bỏ procedure_id.
body = {'question': 'Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?'}

# Kiểm tra nhánh gọi model thật với thủ tục chọn sẵn.
body = {'question': 'Thủ tục đăng ký kết hôn có kết quả là gì?', 'procedure_id': '1.000894'}
```

Đọc `answer`, `status`, `flow`, `source_codes` và thời gian thực tế. Không kết luận toàn hệ thống AI đã đạt chỉ vì health UP, câu OK hoặc một phản hồi HTTP 200.

## 12. Nối backend và đồng bộ sau khi nhận CSDL

Sau khi nhận schema/data SQL, chạy backend theo hướng dẫn dự án. Trong `server/.env`, đặt:

```dotenv
AI_SERVICE_URL=http://127.0.0.1:8000
AI_SERVICE_API_KEY=GIA_TRI_KHOA_CUA_MAY_NAY
AI_SERVICE_TIMEOUT_SECONDS=900
RAG_SYNC_ENABLED=true
RAG_SYNC_TIMEOUT_SECONDS=180
```

Mở file `~/.config/tthc/dvc-keys.env` trên máy mình và sao chép **giá trị khóa** sau `TTHC_API_KEYS=` vào `AI_SERVICE_API_KEY`; không sao chép cả từ `export` hoặc tên biến. Hai phía phải dùng cùng khóa. Khởi động lại backend để nạp cấu hình mới.

Timeout AI dài hơn phục vụ CPU, không làm model phản hồi nhanh hơn. Timeout đồng bộ 180 giây là cấu hình riêng với timeout hỏi đáp; điều chỉnh nếu log đồng bộ thực tế cho thấy cần thiết.

Nếu backend chạy trực tiếp trên cùng Windows còn AI chạy trong WSL, Windows thông thường truy cập dịch vụ Linux qua `localhost`. Kiểm tra từ PowerShell trước:

```powershell
Invoke-RestMethod -Uri "http://localhost:8000/api/v1/health"
```

Chỉ khi lệnh này thành công mới dùng `AI_SERVICE_URL=http://localhost:8000` cho backend Windows. Chiều WSL gọi dịch vụ Windows có quy tắc khác; xem [mạng WSL của Microsoft](https://learn.microsoft.com/en-us/windows/wsl/networking). Không hiểu `localhost` là cùng một máy khi backend ở VPS, container hoặc máy khác.

### Đồng bộ toàn bộ nguồn trên máy mới

1. Import database và áp dụng đúng schema/migration của nhánh code đang dùng. Tham khảo [hướng dẫn nhập và đồng bộ](/home/thawn/worksapce/DVC/docs/import-rag-sync.md).
2. Bật Ollama và AI-service trên máy mới.
3. Bật backend với URL/khóa đúng.
4. Đăng nhập admin, vào **Đồng bộ RAG**.
5. Bấm **Đồng bộ tất cả** để đưa toàn bộ danh mục vào hàng đợi. **Đồng bộ lại trang này** chỉ xử lý các dòng của trang đang xem.
6. Chờ phiên bản DB/RAG khớp và các thủ tục đang áp dụng có trạng thái **Đã đồng bộ**. Bản nháp/ngừng áp dụng phải được loại khỏi nguồn RAG.

Database nhận từ người bàn giao có thể đang ghi `SYNCED`, nhưng máy mới chưa có snapshot/index đúng phiên bản. Backend gửi allowed_procedures kèm ID/mã/phiên bản, nên AI có thể không trả lời dù file nền đã có thủ tục. **Cần yêu cầu đồng bộ lại, không xóa kiểm tra phiên bản để lách lỗi.**

Xuất JSON thủ công là chức năng riêng; không bắt buộc tải file về rồi gửi tay vào AI sau mỗi lần chỉnh sửa.

## 13. Các lần chạy tiếp theo

Không cần cài lại thư viện hoặc nhập lại GGUF mỗi ngày. Sau khi máy đã cấu hình:

1. Mở Ubuntu/WSL, kiểm tra Ollama đang hoạt động; nếu chưa thì chạy `ollama serve`.
2. Mở terminal khác, chạy:

```bash
cd "$HOME/worksapce/DVC/ai-service"
bash scripts/run-ai-v3.sh
```

3. Bật backend/admin khi cần dùng toàn luồng.

Khi đổi GGUF/runtime, phải kiểm tra lại hash, tag và API; không dùng lại prompt v2 mặc định. Khi chỉ cập nhật thủ tục qua admin, dùng đồng bộ RAG, không cần train lại model.

Để dừng AI-service chạy foreground, bấm `Ctrl+C` tại terminal của nó. Dừng AI-service không tự dừng Ollama đang chạy dưới service.

## 14. Nếu muốn nhập model bằng Ollama Windows native

Ollama có ứng dụng Windows, cung cấp CLI và API local cổng 11434 theo [tài liệu Windows chính thức](https://docs.ollama.com/windows). Cài từ [trang tải Ollama](https://ollama.com/download/windows), mở ứng dụng rồi mở PowerShell mới.

Ví dụ bốn file model nằm ở `C:\Users\TEN_WINDOWS\Downloads\dvc-ai-v3`:

```powershell
Set-Location "C:\Users\TEN_WINDOWS\Downloads\dvc-ai-v3"
ollama --version
ollama create tthc-v3:q8 -f .\Modelfile.tthc-v3
ollama list
Invoke-RestMethod -Uri "http://localhost:11434/api/tags"
```

Thực hiện kiểm tra SHA tương tự mục 5 bằng Python đã cài trên Windows trước khi nhập. File Modelfile phải trỏ tới GGUF trên Windows, không trỏ `/home/thawn/...`.

**Mục này chỉ hoàn thành cài Ollama/model trên Windows.** Không dùng nguyên script Bash của dự án trong PowerShell để chạy AI-service. Cài Python/FAISS native và chuyển launcher sang PowerShell chưa được kiểm thử trong dự án.

Không trộn tùy tiện phương án này với mục 6: model nhập vào Ollama Windows không tự xuất hiện trong kho Ollama của Ubuntu WSL. Nếu AI-service trong WSL gọi Ollama Windows thì phải cấu hình địa chỉ/network tương ứng; đó không phải luồng chính của tài liệu này. Để bám hướng dẫn đã chọn, cài cả hai bên trong cùng Ubuntu/WSL.

## 15. Lỗi thường gặp

| Hiện tượng | Kiểm tra và cách xử lý |
|---|---|
| `ollama: command not found` | Đã cài đúng môi trường chưa? Ollama Windows và Ollama Ubuntu là hai bản cài khác nhau |
| Cổng 11434 đã được dùng | Kiểm tra API tags; nếu Ollama đã chạy thì không mở thêm serve |
| Không có `tthc-v3:q8` | Nhập GGUF với đúng tag ở đúng bản Ollama mà AI-service đang gọi |
| GGUF không khớp SHA | Chép/tải lại đúng file; không bỏ assert để tiếp tục |
| Unsupported architecture/GGUF | Đối chiếu phiên bản Ollama với máy xuất model và hướng dẫn Ollama; không sửa trọng số/template cho qua lỗi |
| Thiếu `~/tthc/venv/bin/python` | Đã tạo `.venv` nhưng chưa cấu hình `DVC_AI_PYTHON` trong env.sh |
| Runtime asset mismatch/template differs | Sai gói export hoặc file đã đổi; lấy lại đúng gói v3, không ép bỏ kiểm tra hash |
| Thiếu runtime_assets.py | Kiểm tra thư mục giải nén bị lồng thêm một tầng và TTHC_RUNTIME_ASSETS |
| Thiếu clean.json/gate.json | Kiểm tra file Git và TTHC_ROOT; chạy đúng launcher để tránh biến cũ từ môi trường khác |
| Pip báo thiếu bản phân phối/xung đột | Kiểm tra Python 3.12, Ubuntu/Windows, index và phiên bản gói. Giữ log để đối chiếu, không tùy tiện gỡ pin |
| Không tải được BGE/reranker | Kiểm tra mạng, dung lượng và cache Hugging Face; chưa đủ cache thì không bật offline |
| HTTP 401 ở RAG | Nạp dvc-keys.env trong terminal thử; kiểm tra khóa backend khớp AI-service |
| API hỏi trực tiếp được, backend không có nguồn | Kiểm tra phiên bản đã đồng bộ sau import database; các dòng SYNCED từ máy khác không chứng minh snapshot local sẵn sàng |
| HTTP 409 khi hỏi qua sources | Nguồn chưa khớp phiên bản hoặc đã đổi; đồng bộ lại và mở lại thủ tục |
| HTTP 422 về context | Chọn một thủ tục/hỏi riêng nội dung; không cắt nguồn theo ký tự để ép vừa |
| HTTP 503 nói đáp án bị cắt | Model hết giới hạn sinh; câu chưa hoàn chỉnh, không phải không có dữ liệu |
| AI trả lời chậm hoặc ứng dụng hết thời gian chờ | Backend mặc định 900 giây, `.env` cũ có thể ghi đè; Flutter hiện vẫn 30 giây và chưa nối ở đợt này. Tăng timeout không làm model nhanh hơn |
| Tiến trình bị killed hoặc máy rất chậm | Kiểm tra RAM/swap và tài nguyên cấp WSL; xem log trước khi kết luận lỗi model |
| AI-service UP nhưng app vẫn dùng câu trả lời giả | Kiểm tra repository/provider chat Flutter; health API không tự nối lại phần giao diện |

## 16. Checklist bàn giao hoàn tất

- [ ] Pull đúng code có launcher và adapter v3.
- [ ] Nhận đủ bốn file model, GGUF khớp SHA.
- [ ] Runtime đúng cấu trúc, hash/template kiểm tra thành công.
- [ ] Ollama đang gọi có tag `tthc-v3:q8`.
- [ ] Python `.venv` cài dependency, import và pip check thành công.
- [ ] DVC_AI_PYTHON trỏ đúng Python của máy nhận.
- [ ] BGE/reranker tải đủ, cache RAG chuẩn bị xong.
- [ ] Health có đúng model và prompt_version.
- [ ] Thử hỏi có mã, không có mã và một câu gọi model thật.
- [ ] Backend dùng đúng URL/khóa và đã yêu cầu đồng bộ lại đầy đủ.
- [ ] Phân biệt kiểm thử API với trạng thái nối chat Flutter thực tế.

Giới hạn chất lượng và số đo trước đó nằm trong [báo cáo đánh giá v3](/home/thawn/worksapce/DVC/docs/ai-v3-evaluation-20261130.md); chi tiết cơ chế nằm trong [tài liệu tích hợp](/home/thawn/worksapce/DVC/docs/ai-v3-integration.md).
