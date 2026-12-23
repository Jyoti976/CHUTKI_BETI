"""Fetch pinned dependencies. No user audio leaves the phone."""
from pathlib import Path
import hashlib, subprocess, tempfile

def fetch(url,digest):
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/'download'
        subprocess.run(['curl','--retry','3','-fsSL',url,'-o',str(path)],check=True)
        data=path.read_bytes()
    if hashlib.sha256(data).hexdigest()!=digest:
        raise ValueError("Unrecognized dependency")
    return data

def metadata(key,value):
    # ONNX ModelProto.metadata_props (field 14), short StringStringEntryProto.
    pair=b'\x0a'+bytes([len(key)])+key.encode()+b'\x12'+bytes([len(value)])+value.encode()
    assert len(pair)<128
    return b'\x72'+bytes([len(pair)])+pair

def install(fetch=fetch):
    aar=fetch("https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.12.17/sherpa-onnx-1.12.17.aar",
              "96853e39b5b93f90c7d161cace8eb0898339c7dd6017c9f92975cb330e9d66fd")
    net=fetch("https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM/resolve/f0c48c298fd835726c27956a5d617bad7115627e/voxceleb_resnet34_LM.onnx",
              "7bb2f06e9df17cdf1ef14ee8a15ab08ed28e8d0ef5054ee135741560df2ec068")
    for k,v in dict(framework='wespeaker',output_dim='256',sample_rate='16000',normalize_samples='0',language='en',feature_normalize_type='global-mean').items():
        net+=metadata(k,v)
    for name,data in [('libs/sherpa.aar',aar),('src/main/assets/speaker.onnx',net)]:
        dest=Path('android/app')/name
        dest.parent.mkdir(exist_ok=True,parents=True)
        dest.write_bytes(data)
if __name__=='__main__':
    install()
