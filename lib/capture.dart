import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'domain.dart';

class Capture extends StatefulWidget {
  final Future<void> Function(ValueChanged<String>) listen;
  final Future<void> Function() cancel;
  const Capture(this.listen, this.cancel, {super.key});
  @override
  State<Capture> createState() => _CaptureState();
}

class _CaptureState extends State<Capture> with WidgetsBindingObserver {
  CameraController? lens;
  bool busy = false, active = true, listening = false;
  String message = 'Opening camera…';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    open();
  }

  Future<void> open() async {
    try {
      final cameras = await availableCameras();
      if (!mounted || !active) return;
      final camera = CameraController(
        cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back),
        ResolutionPreset.medium,
        enableAudio: false,
      );
      lens = camera;
      await camera.initialize();
      if (mounted && active) {
        setState(
          () => message =
              'Tap mic and say “take photo” or “start video recording”. Video has no audio.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              message = 'Camera unavailable. Check Android camera permission.',
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        (state == AppLifecycleState.inactive &&
            lens?.value.isInitialized == true)) {
      close();
    }
  }

  void close() {
    if (!active) return;
    active = false;
    widget.cancel();
    lens?.dispose();
    lens = null;
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (active) {
      widget.cancel();
      lens?.dispose();
    }
    active = false;
    super.dispose();
  }

  Future<void> publish(XFile f, bool video) async {
    try {
      if (!active) return;
      await const MethodChannel(
        'chutki/actions',
      ).invokeMethod('media', {'text': f.path, 'video': video});
      message = 'Saved to gallery';
    } finally {
      await File(f.path).delete();
    }
  }

  Future<void> command(String words) async {
    if (!active || !mounted) return;
    final s = normalize(words, 'Chutki Beti');
    if (isStop(s)) {
      close();
      return;
    }
    final c = lens;
    if (c == null || busy || !c.value.isInitialized) return;
    setState(() {
      busy = true;
      listening = false;
    });
    try {
      if (c.value.isRecordingVideo) {
        if (['stop video recording', 'वीडियो बंद करो'].contains(s)) {
          await publish(await c.stopVideoRecording(), true);
        } else {
          message = 'Say “stop video recording”';
        }
        return;
      }
      final photo = ['take photo', 'फोटो खींचो', 'फ़ोटो खींचो'].contains(s);
      if (!photo && !['start video recording', 'वीडियो शुरू करो'].contains(s)) {
        message = 'No matching camera command';
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(photo ? 'Take photo?' : 'Start silent video?'),
          content: const Text('Saved media will be visible in your gallery.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (ok != true || !active) return;
      if (photo) {
        await publish(await c.takePicture(), false);
      } else {
        await c.startVideoRecording();
        message = 'Recording • Say “stop video recording”';
      }
    } catch (_) {
      message = 'Capture or gallery save failed';
    } finally {
      if (mounted && active) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = lens;
    final ready = c?.value.isInitialized ?? false;
    final recording = c?.value.isRecordingVideo ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(recording ? '🔴 Recording' : 'Camera'),
        leading: IconButton(onPressed: close, icon: const Icon(Icons.close)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ready
                    ? CameraPreview(c!)
                    : const Icon(Icons.no_photography),
              ),
            ),
            Padding(padding: const EdgeInsets.all(16), child: Text(message)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filled(
                  onPressed: !ready || busy
                      ? null
                      : () async {
                          if (listening) {
                            await widget.cancel();
                            if (mounted) setState(() => listening = false);
                            return;
                          }
                          setState(() => listening = true);
                          await widget.listen(command);
                        },
                  icon: Icon(listening ? Icons.stop : Icons.mic),
                ),
                if (recording)
                  TextButton(
                    onPressed: () => command('stop video recording'),
                    child: const Text('Stop recording'),
                  ),
                TextButton(onPressed: close, child: const Text('Close camera')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
