"""Rebuild the notebook from the reviewed scripts, never from local assets."""
import json
from pathlib import Path

root=Path(__file__).resolve().parents[1]
cells=[]

def cell(source,kind='code'):
    block=dict(cell_type=kind,metadata={},source=source.splitlines(True))
    if kind=='code':
        block.update(execution_count=None,outputs=[])
    cells.append(block)

cell("""# Chutki Beti • synthetic wake lab
Use a fresh Linux CPU runtime with Python 3.12. No Drive, microphones, tokens or owner data.
eSpeak NG voices generate 16 kHz mono 2 s clips. The baseline uses Hindi/English voices
at 130/165/195 and evaluates held-out Hindi/English/Odia voices at 145/180 with and
without seeded noise. Results are clip rates, never activations per hour or identity tests.
The second experiment adds Odia and longer Hindi phrases. Keep these models out of
the app. Recheck upstream model and dataset licenses before distribution. A display
name does not train an acoustic model.""","markdown")
cell("""import sys, os, tempfile
from pathlib import Path
assert sys.version_info[:2] == (3,12), 'Choose Python 3.12'
os.chdir(tempfile.mkdtemp(prefix='chutki-synthetic-'))
os.environ.update(OPENBLAS_NUM_THREADS='1',OMP_NUM_THREADS='1')
""")
for path in ['tools/wake-requirements.txt','tools/train_wake.py','tools/wake_multilingual.py','tools/wake_reference.py','tools/check_wake.sh','android/wake-research/OpenWakeEngine.kt','test/WakeParity.kt']:
    cell("Path(%r).parent.mkdir(parents=True,exist_ok=True)\nPath(%r).write_text(%r)"%(path,path,(root/path).read_text()))
cell("""import subprocess
def run(*args):
    subprocess.run(args,check=True)
run(sys.executable,'-m','venv','env')
py='env/bin/python'
run(py,'-m','pip','install','-r','tools/wake-requirements.txt')
run(py,'-m','pip','install','--no-deps','openwakeword==0.6.0')
run(py,'tools/train_wake.py')
run(py,'tools/wake_multilingual.py')""")
cell("""import json, hashlib
for folder in (Path('.'),Path('multilingual')):
    info=json.loads((folder/'research.json').read_text())
    assert hashlib.sha256((folder/'research.onnx').read_bytes()).hexdigest()==info['sha256']
    print(folder,info,'false rate',info['false_matches']/info['negative'],'miss rate',info['misses']/info['positive'])
""")
cell("""## Kotlin reference comparison
JVM only. JDK 17 and Kotlin 2.1.0 required. If the baseline digest differs, investigate the
runtime instead of replacing the pin. The expanded model remains unapproved. Never
pass an untrusted ONNX file to inference.""","markdown")
cell("""import zipfile
url='https://github.com/JetBrains/kotlin/releases/download/v2.1.0/kotlin-compiler-2.1.0.zip'
for u,out in [(url,'compiler.zip'),(url+'.sha256','checksum'),('https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime/1.17.1/onnxruntime-1.17.1.jar','ort.jar')]:
    run('curl','-fsSL',u,'-o',out)
assert hashlib.sha256(Path('compiler.zip').read_bytes()).hexdigest()==Path('checksum').read_text().split()[0]
run('unzip','-qo','compiler.zip')
os.environ['PATH']=str(Path('env/bin').resolve())+':'+str(Path('kotlinc/bin').resolve())+':'+os.environ['PATH']
run('bash','tools/check_wake.sh',str(Path.cwd()),str(Path('ort.jar').resolve()))
""")
book=dict(nbformat=4,nbformat_minor=4,metadata={'kernelspec':{'display_name':'Python 3','language':'python','name':'python3'}},cells=cells)
(root/'tools'/'ChutkiWake.ipynb').write_text(json.dumps(book,indent=1,ensure_ascii=False)+'\n')
