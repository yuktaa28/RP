import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../data/models.dart';
import 'analysis.dart';

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen(this.patient, {super.key});
  final Patient patient;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  static const _channel = MethodChannel('retinapulse/images');
  Uint8List? _image;
  String? _error;
  bool _busy = false;

  Future<void> _pick(String method) async {
    final l = context.l;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await _channel.invokeMethod<Uint8List>(method, {
        'guide': l.guide,
        'takePhoto': l.takePhoto,
        'cancel': l.cancel,
        'chooseImage': l.chooseImage,
      });
      if (image == null || !mounted) return;
      // Reject corrupt image data before analysis. Bound the decoded preview.
      final codec = await ui.instantiateImageCodec(
        image,
        targetWidth: 128,
        targetHeight: 128,
      );
      try {
        (await codec.getNextFrame()).image.dispose();
      } finally {
        codec.dispose();
      }
      _image = image;
    } on PlatformException catch (e) {
      _error = switch (e.code) {
        'permission' => l.permission,
        'invalid' => l.invalidImage,
        _ => l.unavailable,
      };
    } catch (_) {
      _error = l.invalidImage;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final quality = await ref.read(qualityProvider).assess(_image!);
      if (mounted) {
        final retake = await context.push<bool>(
          '/quality',
          extra: Draft(widget.patient, _image!, quality),
        );
        if (retake == true) _image = null;
      }
    } catch (_) {
      if (mounted) _error = context.l.analysisError;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.capture)),
      body: PageBody(
        children: [
          const Stage(2),
          gap,
          Text(l.guide, style: context.type.titleMedium),
          smallGap,
          Text(l.sampleHint),
          gap,
          AspectRatio(
            aspectRatio: 1.15,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: ColoredBox(
                color: ink,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_image != null)
                      RetinalPhoto(_image!)
                    else
                      const Icon(
                        Icons.visibility_outlined,
                        color: Color(0xff97dbd4),
                        size: 68,
                      ),
                    Center(
                      child: FractionallySizedBox(
                        heightFactor: 0.83,
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xff80efde),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          gap,
          if (_busy) ...[const LinearProgressIndicator(), gap],
          if (_error != null) ...[
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            gap,
          ],
          if (_image != null) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _check,
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(l.checkQuality),
            ),
            smallGap,
          ],
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _pick('camera'),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(l.takePhoto),
          ),
          smallGap,
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pick('gallery'),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l.chooseImage),
          ),
        ],
      ),
    );
  }
}
