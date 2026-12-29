import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'tools'))
from review_wake import HEADS, validate

for pin, n in HEADS.items():
    source = dict(sha256=pin, training=n, sample_rate=16000, samples=32000,
                  threshold=0.5, features='openWakeWord 0.6.0 mean of 96-D embeddings',
                  synthetic_only=True)
    validate(source, pin)
    for key, value in dict(sample_rate=8000, samples=16000, threshold=0,
                           synthetic_only=False, training=0, sha256='f'*64,
                           features='unknown').items():
        try:
            validate({**source, key:value}, pin)
        except ValueError:
            continue
        raise AssertionError(key)
print('Both research profiles checked, 14 metadata substitutions rejected')
