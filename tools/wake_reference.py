"""Produce synthetic, temporary test vectors only in a local scratch directory."""
import os
import sys
from pathlib import Path
import numpy as np
import onnxruntime as ort

base=Path(sys.argv[1]).resolve()
os.chdir(base)
from train_wake import synth_pcm, features

session=ort.InferenceSession(str(base/'research.onnx'),providers=['CPUExecutionProvider'])
for name,pcm in [
    ('noise', ((np.arange(32000)*7919)%24001-12000).astype(np.int16)),
    ('positive', synth_pcm('चुटकी बेटी','hi+f3',145,0)),
    ('negative', synth_pcm('समय बताओ','hi+f3',145,180))
]:
    mean=features._get_embeddings(pcm).mean(axis=0,keepdims=True)
    expected=float(session.run(None,{'features':mean})[0][0,0])
    if name=='positive' and expected<.5:
        raise ValueError('Missed synthetic positive')
    if name=='negative' and expected>=.5:
        raise ValueError('False match')
    pcm.astype('<i2').tofile(base/(name+'.pcm'))
    print(expected)
