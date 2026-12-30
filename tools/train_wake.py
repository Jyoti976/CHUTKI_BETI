"""Research only. Synthetic eSpeak NG samples, no file or microphone input.
Linux Colab, Python 3.12. Install tools/wake-requirements.txt then run
python train_wake.py [optional synthetic public phrase ...] in a scratch folder.
"""
import ctypes as c
import hashlib
import json
from pathlib import Path
import sys
from urllib.request import urlopen

import espeakng_loader as speech
import numpy as np
import onnx
from onnx import helper as h, numpy_helper
import onnxruntime as ort
from openwakeword.utils import AudioFeatures
from scipy.signal import resample_poly
from sklearn.linear_model import LogisticRegression

def fetch(name, sha):
    p = Path(name+'.onnx')
    if not p.exists():
        with urlopen('https://github.com/dscripka/openWakeWord/releases/download/v0.5.1/'+p.name, timeout=60) as r:
            p.write_bytes(r.read(8000000))
    if hashlib.sha256(p.read_bytes()).hexdigest()!=sha:
        raise ValueError('Wrong feature model')
    return str(p)

features = AudioFeatures(
    fetch('melspectrogram','ba2b0e0f8b7b875369a2c89cb13360ff53bac436f2895cced9f479fa65eb176f'),
    fetch('embedding_model','70d164290c1d095d1d4ee149bc5e00543250a7316b59f31d056cff7bd3075c1f'))
engine=speech.load_library()
rate=engine.espeak_Initialize(2,0,str(Path(speech.get_data_path()).parent).encode(),0)
if rate<=0:
    raise RuntimeError('Speech engine unavailable')
samples=[]
@c.CFUNCTYPE(c.c_int,c.POINTER(c.c_short),c.c_int,c.c_void_p)
def receive(data,n,events):
    if data and n:
        samples.append(np.ctypeslib.as_array(data,shape=(n,)).copy())
    return 0

engine.espeak_SetSynthCallback(receive)
rng=np.random.default_rng(27)
def synth_pcm(text,voice,speed,noise):
    samples.clear()
    if engine.espeak_SetVoiceByName(voice.encode()) or engine.espeak_SetParameter(1,speed,0):
        raise ValueError('Unsupported synthetic voice')
    b=text.encode()
    if engine.espeak_Synth(b,len(b)+1,0,1,0,1,None,None):
        raise RuntimeError('Synthesis failed')
    x=resample_poly(np.concatenate(samples).astype(float),16000,rate)
    out=rng.normal(0,noise,32000)
    start=max(0,16000-len(x)//2)
    out[start:start+len(x)]+=x[:32000-start]
    pcm=np.clip(out,-32768,32767).astype(np.int16)
    return pcm

def synth(*args):
    return features._get_embeddings(synth_pcm(*args)).mean(axis=0)

if __name__ == '__main__':
    positives=sys.argv[1:] or ['चुटकी','चुटकी बेटी','Chutki','Chutki Beti']
    negatives=['छुट्टी','बेटी','समय बताओ','छोटी','चाबी','सो जाओ','ticket','city','music','hello','pretty','cookie']
    def dataset(voices,speeds):
        rows=[(synth(word,v,s,noise),int(word in positives)) for v in voices
              for s in speeds for noise in (0,180) for word in positives+negatives]
        return np.stack([x for x,y in rows]),np.array([y for x,y in rows])

    x,y=dataset(['hi','en-us'],[130,165,195])
    test,truth=dataset(['hi+f3','en-us+m3','or'],[145,180])
    model=LogisticRegression(class_weight='balanced',max_iter=1000).fit(x,y)
    graph=h.make_graph([h.make_node('Gemm',['features','W','B'],['logit']),
                        h.make_node('Sigmoid',['logit'],['probability'])],
        'synthetic_trial',[h.make_tensor_value_info('features',1,[None,96])],
        [h.make_tensor_value_info('probability',1,[None,1])],
        [numpy_helper.from_array(a.astype('float32'),name) for a,name in
         [(model.coef_.T,'W'),(model.intercept_,'B')]])
    net=h.make_model(graph,opset_imports=[h.make_opsetid('',17)],ir_version=9)
    onnx.checker.check_model(net)
    raw=net.SerializeToString()
    scores=ort.InferenceSession(raw,providers=['CPUExecutionProvider']).run(None,{'features':test})[0][:,0]
    np.testing.assert_allclose(scores,model.predict_proba(test)[:,1],atol=1e-5)
    result=dict(sha256=hashlib.sha256(raw).hexdigest(),sample_rate=16000,samples=32000,
                features='openWakeWord 0.6.0 mean of 96-D embeddings',threshold=0.5,
                synthetic_only=True,training=len(y),positive=int(truth.sum()),negative=int((truth==0).sum()),
                misses=int(sum((scores<.5)&(truth==1))),false_matches=int(sum((scores>=.5)&(truth==0))))
    Path('research.onnx').write_bytes(raw)
    Path('research.json').write_text(json.dumps(result,indent=2))
    print(result)
