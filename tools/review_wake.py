"""Offline admission to research ONLY. Accept no arbitrary model or metadata."""
import hashlib
import json
import math
import sys
from pathlib import Path

# Out-of-band pins from the reproducible lab, never supplied by an import.
PINS = {
    'melspectrogram.onnx': 'ba2b0e0f8b7b875369a2c89cb13360ff53bac436f2895cced9f479fa65eb176f',
    'embedding_model.onnx': '70d164290c1d095d1d4ee149bc5e00543250a7316b59f31d056cff7bd3075c1f',
}
HEADS = {
    'ab1abb3ff584611364c86c3dcfec14e1a7d916dc443469a6eead85ced09f33ff': 192,
    '6d4736142fd17447894851a1a6919fca0e83273b3826c6d8edb494a793684d87': 252,
}


def read(folder, name, limit):
    path = folder / name
    if path.is_symlink() or not path.is_file():
        raise ValueError('Expected regular file')
    with path.open('rb') as source:
        data = source.read(limit + 1)
    if not 0 < len(data) <= limit:
        raise ValueError('File length refused')
    return data


def validate(info, digest):
    if (digest not in HEADS or info.get('sha256') != digest or
            info.get('training') != HEADS[digest] or info.get('sample_rate') != 16000 or
            info.get('samples') != 32000 or info.get('threshold') != 0.5 or
            info.get('features') != 'openWakeWord 0.6.0 mean of 96-D embeddings' or
            info.get('synthetic_only') is not True):
        raise ValueError('Untrusted classifier or metadata')


def review(folder):
    for name, pin in PINS.items():
        if hashlib.sha256(read(folder, name, 8000000)).hexdigest() != pin:
            raise ValueError('Unknown feature model')
    data = read(folder, 'research.onnx', 4096)
    digest = hashlib.sha256(data).hexdigest()
    validate(json.loads(read(folder, 'research.json', 4096)), digest)
    # Only parse previously pinned bytes. No external weight resolution.
    import onnx
    net = onnx.load_from_string(data)
    onnx.checker.check_model(net)
    if ([n.op_type for n in net.graph.node] != ['Gemm', 'Sigmoid'] or
            any(i.external_data or i.data_type != onnx.TensorProto.FLOAT or
                not all(math.isfinite(x) for x in onnx.numpy_helper.to_array(i).flat)
                for i in net.graph.initializer)):
        raise ValueError('Unexpected classifier')
    print('Research only, distribution disabled', digest)


if __name__ == '__main__':
    review(Path(sys.argv[1]))
