"""Versioned assets shared with training; only a tokenizer runs in this process."""
from importlib import util
from pathlib import Path
from copy import deepcopy

from app.services.source_answers import question_view


class ContextBudgetExceeded(ValueError):
    pass


class V3Runtime:
    def __init__(self, root, model):
        root = Path(root)
        loader = root / 'runtime_assets.py'
        if not loader.is_file():
            raise RuntimeError('Thiếu runtime v3: ' + str(loader))
        spec = util.spec_from_file_location('dvc_frozen_v3_runtime', loader)
        module = util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self._assets = module.RuntimeAssets(root)
        expected = self._assets.manifest.get('model_tag')
        actual = model if ':' in model else model + ':latest'
        if expected and actual != expected:
            raise RuntimeError(f'Runtime v3 dành cho {expected}, nhưng OLLAMA_MODEL đang là {actual}.')
        self.core, self.guard = self._assets.core, self._assets.guard
        self.version = self.core.VERSION
        self._overflow = module.ContextTooLong

    def view(self, question, pids, by_id):
        selected = dict(by_id)
        trace = []
        for pid in pids:
            proc, focus = question_view(question, by_id[pid])
            selected[pid] = self._renderable(proc)
            if focus:
                trace.append({'pid': pid, **focus})
        return selected, trace

    @staticmethod
    def _renderable(proc):
        # Omit unknown counts only in a rendering copy: the frozen renderer
        # accepts absent counts but not null. No zero quantity is asserted.
        proc = deepcopy(proc)
        for paper in proc.get('ho_so') or []:
            for key in ('so_ban_chinh', 'so_ban_sao'):
                if paper.get(key) is None:
                    paper.pop(key, None)
        return proc

    def evidence_messages(self, question, pids, by_id):
        # Evidence verification does not need a generation token budget.
        selected = {pid: self._renderable(by_id[pid]) for pid in pids}
        messages = self.core.build_messages(question, pids, selected, k=len(pids))[0]
        # References omitted by the frozen generation renderer may still be
        # quoted verbatim. Enrich verification evidence only from canonical data.
        laws = [str(item.get('ma') or '') + ': ' + str(item.get('ten') or '')
                for pid in pids for item in by_id[pid].get('can_cu') or []]
        if laws:
            suffix = '\n\nCÂU HỎI: ' + question
            text = messages[-1]['content']
            assert text.endswith(suffix)
            messages[-1]['content'] = text[:-len(suffix)] + '\nCăn cứ pháp lý trong nguồn:\n' + '\n'.join(laws) + suffix
        return messages

    def messages(self, question, pids, by_id, *, num_ctx, num_predict):
        selected, trace = self.view(question, pids, by_id)
        try:
            messages, meta = self._assets.messages(question, pids, selected,
                k=len(pids), num_ctx=num_ctx, num_predict=num_predict)
        except self._overflow as error:
            raise ContextBudgetExceeded(str(error)) from error
        meta['focus'] = trace
        return messages, meta

    def verify(self, answer, question, messages, pids, by_id):
        return self._assets.verify(answer, question, messages, pids, by_id)
