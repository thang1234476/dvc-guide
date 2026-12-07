import json
import re

import httpx
import numpy as np
import pytest
import pytest_asyncio

from app.integrations.ollama.client import OllamaClient
from app.main import app
from app.services.rag_service import RagService
from app.services.retrieval import Retriever


def tokens(text):
    return re.findall(r'\w+', text.lower())


def embed(texts):
    import hashlib
    result = np.zeros((len(texts), 32), dtype='float32')
    for i, text in enumerate(texts):
        for token in tokens(text):
            result[i, hashlib.md5(token.encode()).digest()[0] % 32] += 1
        result[i] /= max(float(np.linalg.norm(result[i])), 1)
    return result


@pytest.fixture
def retriever(tmp_path, monkeypatch):
    data = tmp_path / 'data'
    data.mkdir()
    (data / 'clean.json').write_text('[]')
    (data / 'gate.json').write_text(json.dumps({'TAU': .1}))
    monkeypatch.setenv('TTHC_ROOT', str(tmp_path))
    monkeypatch.setenv('TTHC_API_KEYS', 'test-private-key')
    return Retriever(str(data / 'clean.json'), str(tmp_path / 'cache'), embed_fn=embed,
                     rerank_fn=lambda query, texts: np.array([len(set(tokens(query)) & set(tokens(t))) + .5 for t in texts]),
                     tok_fn=tokens, runtime_path=str(tmp_path / 'runtime/state.json'), log=lambda message: None)


@pytest_asyncio.fixture
async def client(retriever):
    async with httpx.AsyncClient(base_url='http://ollama', transport=httpx.MockTransport(
            lambda request: httpx.Response(503))) as upstream:
        app.state.rag_service = RagService(OllamaClient(upstream, ''), retriever=retriever)
        async with httpx.AsyncClient(base_url='http://app', transport=httpx.ASGITransport(app),
                                     headers={'X-API-Key': 'test-private-key'}) as client:
            yield client


# Portable v3 runtime fixtures: a tiny tokenizer, no Ollama or model weights.
from pathlib import Path
from copy import deepcopy
from types import SimpleNamespace
import hashlib
import shutil

@pytest.fixture(scope='session')
def procedures():
    path=Path(__file__).parent/'fixtures/v3/procedures.json'
    return {p['ma_thu_tuc']:p for p in json.loads(path.read_text())}


@pytest.fixture(scope='session')
def runtime(tmp_path_factory):
    """Real frozen runtime loader with a tiny offline tokenizer, never model weights."""
    from tokenizers import Tokenizer
    from tokenizers.models import WordLevel
    from tokenizers.pre_tokenizers import Whitespace
    from transformers import PreTrainedTokenizerFast
    from app.integrations.v3_runtime import V3Runtime
    root=tmp_path_factory.mktemp('v3-assets')
    fixtures=Path(__file__).parent/'fixtures/v3'
    for source,target in [('v3_core.py','model_core.py'),('v3_guard.py','guard_v3.py'),('v3_assets.py','runtime_assets.py')]:
        shutil.copy2(fixtures/source,root/target)
    encoder=Tokenizer(WordLevel({'[UNK]':0,'[PAD]':1,'[EOS]':2},unk_token='[UNK]'))
    encoder.pre_tokenizer=Whitespace()
    tokenizer=PreTrainedTokenizerFast(tokenizer_object=encoder,unk_token='[UNK]',pad_token='[PAD]',eos_token='[EOS]')
    tokenizer.chat_template=(fixtures/'chat_template.jinja').read_text()
    tokenizer.save_pretrained(root/'tokenizer')
    files={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
    (root/'runtime_manifest.json').write_text(json.dumps({'model_tag':'tthc-v3:q8','files_sha256':files,
        'template_sha256':hashlib.sha256(tokenizer.chat_template.encode()).hexdigest()}))
    return V3Runtime(root,'tthc-v3:q8')


class V3Retriever:
    def __init__(self, records):
        self.state = SimpleNamespace(by_id=deepcopy(records))
        self.ids, self.scores = [], {}
    def scoped_state(self, allowed):
        return self.state
    def search(self, query, state=None):
        return list(self.ids), dict(self.scores), (state or self.state).by_id

class V3Ollama:
    model = 'tthc-v3:q8'
    num_ctx, num_predict = 8192, 900
    def __init__(self, answer):
        self.answer, self.calls, self.options = answer, [], []
    async def chat(self, messages, *args, **kwargs):
        self.calls.append(messages)
        self.options.append(kwargs)
        return self.answer

@pytest.fixture
def service_factory(procedures, runtime, tmp_path, monkeypatch):
    from app.services.rag_service import RagService
    data = tmp_path/'data'; data.mkdir()
    (data/'clean.json').write_text('[]')
    (data/'gate.json').write_text('{"TAU":0.86}')
    monkeypatch.setenv('TTHC_ROOT', str(tmp_path))
    monkeypatch.setenv('TTHC_API_KEYS', 'test-key')
    def make(answer='', records=None):
        rag = V3Retriever(procedures if records is None else records)
        ollama = V3Ollama(answer)
        return RagService(ollama, retriever=rag, runtime=runtime), ollama, rag
    return make
