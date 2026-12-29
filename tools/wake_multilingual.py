"""Synthetic-only evaluation of extra aliases, separate from the pinned JVM baseline."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

PHRASES = ['चुटकी', 'चुटकी बेटी', 'हे चुटकी', 'मेरी प्यारी चुटकी',
           'Hey Chutki', 'Chutki', 'Chutki Beti', 'ଚୁଟକି', 'ଚୁଟକି ବେଟି']


def run():
    script = Path(__file__).resolve().with_name('train_wake.py')
    target = Path('multilingual')
    target.mkdir(mode=0o700, exist_ok=False)
    subprocess.run([sys.executable, str(script), *PHRASES], cwd=target, check=True)
    report = json.loads((target/'research.json').read_text())
    data = (target/'research.onnx').read_bytes()
    if not report['synthetic_only'] or hashlib.sha256(data).hexdigest()!=report['sha256']:
        raise ValueError('Unverified artifact')
    report.update(phrases=PHRASES, noise_std_pcm=[0,180], seed=27,
                  negative_clip_trigger_rate=report['false_matches']/report['negative'],
                  positive_clip_miss_rate=report['misses']/report['positive'],
                  approved_for_app=False)
    (target/'evaluation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
    print(json.dumps(report,ensure_ascii=False))


if __name__ == '__main__':
    run()
