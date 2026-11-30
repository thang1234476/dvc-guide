"""Load only the exported tokenizer/rules; generation remains in Ollama."""
import hashlib
import importlib.util
import json
from pathlib import Path


class ContextTooLong(ValueError):
    pass


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class RuntimeAssets:
    def __init__(self, root):
        from transformers import AutoTokenizer
        self.root = Path(root)
        self.manifest = json.loads((self.root/'runtime_manifest.json').read_text())
        for name, checksum in self.manifest['files_sha256'].items():
            path = self.root/name
            if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != checksum:
                raise ValueError('Runtime asset mismatch: '+name)
        self.core = load_module('tthc_v3_frozen_core', self.root/'model_core.py')
        self.guard = load_module('tthc_v3_frozen_guard', self.root/'guard_v3.py')
        self.tokenizer = AutoTokenizer.from_pretrained(self.root/'tokenizer', local_files_only=True)
        actual = hashlib.sha256(self.tokenizer.chat_template.encode()).hexdigest()
        if actual != self.manifest['template_sha256']:
            raise ValueError('Chat template differs from training')

    def messages(self, question, pids, by_id, *, k=2, num_ctx=8192, num_predict=900):
        if any(pid not in by_id for pid in pids[:k]):
            raise KeyError('Procedure no longer exists in the active catalog')
        messages, trace = self.core.build_messages(question, pids, by_id, k=k)
        text = self.tokenizer.apply_chat_template(messages, tokenize=False,
            add_generation_prompt=True, enable_thinking=False)
        count = len(self.tokenizer(text, add_special_tokens=False)['input_ids'])
        if count + num_predict > num_ctx:
            raise ContextTooLong('Full selected context needs '+str(count)+' prompt tokens; ask a narrower question or select a procedure.')
        return messages, {'input_tokens':count, 'trace':trace, 'version':self.core.VERSION}

    def verify(self, answer, question, messages, pids, by_id, done_reason='stop'):
        if done_reason == 'length': return False, 'Đáp án bị cắt do hết token'
        if answer.strip() == self.core.NO_INFO: return True, 'no_info'
        return self.guard.verify_answer(answer, self.core.source_context(messages, question),
                                        [by_id[pid]['ten'] for pid in pids])
