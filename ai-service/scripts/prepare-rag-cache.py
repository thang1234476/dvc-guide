"""Prepare the existing RAG cache before serving, without modifying source data."""
import argparse
import os
from pathlib import Path
import sys
import time


def main():
    root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--threads', type=int, default=min(8, os.cpu_count() or 2))
    parser.add_argument('--data', default=str(root/'data/clean.json'))
    parser.add_argument('--cache', default=str(root/'cache'))
    parser.add_argument('--runtime', default=str(root/'runtime/rag-state.json'))
    args = parser.parse_args()
    if args.threads < 1:
        parser.error('--threads must be positive')
    for name in ('OMP_NUM_THREADS', 'MKL_NUM_THREADS', 'OPENBLAS_NUM_THREADS'):
        os.environ[name] = str(args.threads)
    os.environ.setdefault('HF_HOME', str(Path.home()/'AI-Storage/cache/huggingface'))
    os.environ.setdefault('TORCH_HOME', str(Path.home()/'AI-Storage/cache/torch'))
    sys.path.insert(0, str(root))
    from app.services.retrieval import Retriever
    started = time.perf_counter()
    index = Retriever(args.data, args.cache, runtime_path=args.runtime)
    print(f'Cache sẵn sàng: {len(index.state.by_id)} thủ tục, '
          f'{len(index.state.texts)} đoạn, {time.perf_counter()-started:.1f} giây.')


if __name__ == '__main__':
    main()
