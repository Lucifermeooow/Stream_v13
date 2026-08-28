import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:rtmp_streaming/rtmp_streaming.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _rtmpController =
      TextEditingController(
    text:
        'rtmp://userId-3125-1b12964663-stream-proxy.cloud.red5.net:1935/live/multistream-test',
  );

  final TextEditingController _oauthBackendController =
      TextEditingController();

  CameraController? _camera;

  bool _initialized = false;
  bool _live = false;
  bool _busy = false;
  bool _muted = false;

  String _status = 'جاهز للبث';

  final Map<String, bool> _destinations = {
    'YouTube': true,
    'Facebook': true,
    'TikTok': true,
  };

  @override
  void dispose() {
    _rtmpController.dispose();
    _oauthBackendController.dispose();
    _camera?.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  // ============================================================
  // CAMERA
  // ============================================================

  Future<void> _prepareCamera() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _status = 'جاري تجهيز الكاميرا...';
    });

    try {
      final cameraPermission =
          await Permission.camera.request();

      final microphonePermission =
          await Permission.microphone.request();

      if (!cameraPermission.isGranted ||
          !microphonePermission.isGranted) {
        throw Exception(
          'يجب السماح للكاميرا والميكروفون.',
        );
      }

      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw Exception(
          'لم يتم العثور على كاميرا.',
        );
      }

      final controller = CameraController(
        ResolutionPreset.high,
        enableAudio: true,
        androidUseOpenGL: true,
      );

      await controller.initialize(
        cameras.first,
      );

      await controller.setAudioSettings(
        128 * 1024,
      );

      await controller.setVideoSettings(
        bitrate: 1500 * 1024,
      );

      await controller.setFrameRate(30);

      if (Platform.isAndroid) {
        await controller.setForceBt709Color(true);
        await controller.setRtmpShouldSendPings(true);
      }

      await _camera?.dispose();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _camera = controller;
        _initialized = true;
        _status = 'الكاميرا جاهزة';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'خطأ في الكاميرا: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ============================================================
  // START STREAM
  // ============================================================

  Future<void> _startStreaming() async {
    if (_busy || _live) return;

    final url = _rtmpController.text.trim();

    if (!url.startsWith('rtmp://') &&
        !url.startsWith('rtmps://')) {
      _showMessage(
        'اكتب RTMP URL صحيح.',
      );
      return;
    }

    if (!_initialized || _camera == null) {
      await _prepareCamera();

      if (!_initialized || _camera == null) {
        return;
      }
    }

    setState(() {
      _busy = true;
      _status = 'جاري بدء البث...';
    });

    try {
      /*
       * rtmp_streaming 1.0.8
       *
       * نستخدم startVideoStreaming().
       */

      await _camera!.startVideoStreaming(
        url,
      );

      await WakelockPlus.enable();

      if (!mounted) return;

      setState(() {
        _live = true;
        _status =
            'LIVE — البث متصل بالسيرفر';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _live = false;
          _status =
              'فشل بدء البث: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ============================================================
  // STOP STREAM
  // ============================================================

  Future<void> _stopStreaming() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _status = 'جاري إيقاف البث...';
    });

    /*
     * لا نستدعي stopStreaming()
     *
     * لأن الـCameraController الموجود في بيئة البناء
     * لا يحتوي على هذه الدالة.
     *
     * نغلق الـController نفسه بعد البث.
     */

    try {
      await _camera?.dispose();
    } catch (_) {}

    await WakelockPlus.disable();

    if (!mounted) return;

    setState(() {
      _camera = null;
      _initialized = false;
      _live = false;
      _busy = false;
      _status = 'تم إيقاف البث';
    });
  }

  // ============================================================
  // MUTE
  // ============================================================

  Future<void> _toggleMute() async {
    if (_camera == null || !_initialized) {
      return;
    }

    try {
      final newMutedState = !_muted;

      await _camera!.setHasAudio(
        !newMutedState,
      );

      if (!mounted) return;

      setState(() {
        _muted = newMutedState;
      });

      _showMessage(
        _muted
            ? 'تم كتم الميكروفون'
            : 'تم تشغيل الميكروفون',
      );
    } catch (e) {
      _showMessage(
        'تعذر تغيير الصوت: $e',
      );
    }
  }

  // ============================================================
  // SWITCH CAMERA
  // ============================================================

  Future<void> _switchCamera() async {
    if (_camera == null || !_initialized) {
      return;
    }

    try {
      /*
       * لا نمرر camera.name.
       *
       * هذا الإصدار يستخدم switchCamera()
       * بدون String.
       */

      await _camera!.switchCamera();

      _showMessage(
        'تم تغيير الكاميرا',
      );
    } catch (e) {
      _showMessage(
        'تعذر تغيير الكاميرا: $e',
      );
    }
  }

  // ============================================================
  // OAUTH
  // ============================================================

  Future<void> _connectProvider(
    String provider,
  ) async {
    final backend =
        _oauthBackendController.text.trim();

    if (backend.isEmpty) {
      _showMessage(
        'ضع رابط OAuth Backend أولاً.',
      );
      return;
    }

    final base =
        backend.replaceFirst(
      RegExp(r'/+$'),
      '',
    );

    final uri = Uri.tryParse(
      '$base/auth/$provider/start',
    );

    if (uri == null) {
      _showMessage(
        'رابط الـBackend غير صحيح.',
      );
      return;
    }

    try {
      final opened = await launchUrl(
        uri,
        mode:
            LaunchMode.externalApplication,
      );

      if (!opened) {
        _showMessage(
          'تعذر فتح صفحة تسجيل الدخول.',
        );
      }
    } catch (e) {
      _showMessage(
        'خطأ في تسجيل الدخول: $e',
      );
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
    String message,
  ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration:
              const Duration(seconds: 2),
        ),
      );
  }

  // ============================================================
  // DESTINATION
  // ============================================================

  Widget _destination(
    String name,
    IconData icon,
  ) {
    return SwitchListTile(
      contentPadding:
          EdgeInsets.zero,
      secondary: Icon(icon),
      title: Text(name),
      value:
          _destinations[name] ?? false,
      onChanged: _live
          ? null
          : (value) {
              setState(() {
                _destinations[name] =
                    value;
              });
            },
    );
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Stream v13',
        ),
        centerTitle: true,
      ),

      body: ListView(
        padding:
            const EdgeInsets.all(16),

        children: [

          // CAMERA PREVIEW
          Container(
            height: 260,

            clipBehavior:
                Clip.antiAlias,

            decoration:
                BoxDecoration(
              color: Colors.black,

              borderRadius:
                  BorderRadius.circular(
                20,
              ),
            ),

            child:
                _initialized &&
                        _camera != null
                    ? CameraPreview(
                        _camera!,
                      )
                    : const Center(
                        child: Icon(
                          Icons
                              .videocam_outlined,
                          size: 72,
                          color:
                              Colors.white38,
                        ),
                      ),
          ),

          const SizedBox(
            height: 14,
          ),

          // STATUS
          Container(
            padding:
                const EdgeInsets.all(
              14,
            ),

            decoration:
                BoxDecoration(
              color: _live
                  ? Colors.red
                      .withOpacity(
                      0.15,
                    )
                  : Colors.white
                      .withOpacity(
                      0.05,
                    ),

              borderRadius:
                  BorderRadius.circular(
                14,
              ),
            ),

            child: Row(
              children: [

                Icon(
                  _live
                      ? Icons.circle
                      : Icons.info_outline,

                  size: 14,

                  color: _live
                      ? Colors.red
                      : Colors.white54,
                ),

                const SizedBox(
                  width: 10,
                ),

                Expanded(
                  child: Text(
                    _status,

                    style:
                        TextStyle(
                      color: _live
                          ? Colors.redAccent
                          : Colors.white70,

                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 16,
          ),

          // RTMP
          TextField(
            controller:
                _rtmpController,

            enabled: !_live,

            maxLines: 2,

            decoration:
                const InputDecoration(
              labelText:
                  'Server RTMP Ingest URL',

              prefixIcon:
                  Icon(Icons.link),

              border:
                  OutlineInputBorder(),
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          const Text(
            'البث يخرج من الموبايل إلى Red5 / Multistream Server.',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),

          const SizedBox(
            height: 18,
          ),

          // OAUTH BACKEND
          TextField(
            controller:
                _oauthBackendController,

            enabled: !_live,

            decoration:
                const InputDecoration(
              labelText:
                  'OAuth Backend HTTPS URL',

              hintText:
                  'https://your-server.onrender.com',

              prefixIcon:
                  Icon(Icons.cloud),

              border:
                  OutlineInputBorder(),
            ),
          ),

          const SizedBox(
            height: 14,
          ),

          const Text(
            'ربط الحسابات',
            style: TextStyle(
              fontSize: 18,
              fontWeight:
                  FontWeight.bold,
            ),
          ),

          const SizedBox(
            height: 8,
          ),

          // YOUTUBE + FACEBOOK
          Row(
            children: [

              Expanded(
                child:
                    OutlinedButton(
                  onPressed: _live
                      ? null
                      : () =>
                          _connectProvider(
                            'youtube',
                          ),

                  child:
                      const Text(
                    'YouTube Login',
                  ),
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              Expanded(
                child:
                    OutlinedButton(
                  onPressed: _live
                      ? null
                      : () =>
                          _connectProvider(
                            'facebook',
                          ),

                  child:
                      const Text(
                    'Facebook Login',
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 8,
          ),

          // TIKTOK
          SizedBox(
            width: double.infinity,

            child:
                OutlinedButton(
              onPressed: _live
                  ? null
                  : () =>
                      _connectProvider(
                        'tiktok',
                      ),

              child:
                  const Text(
                'TikTok Login',
              ),
            ),
          ),

          const SizedBox(
            height: 18,
          ),

          const Text(
            'منصات البث',
            style: TextStyle(
              fontSize: 18,
              fontWeight:
                  FontWeight.bold,
            ),
          ),

          _destination(
            'YouTube',
            Icons.play_circle_fill,
          ),

          _destination(
            'Facebook',
            Icons.facebook,
          ),

          _destination(
            'TikTok',
            Icons.live_tv,
          ),

          const SizedBox(
            height: 12,
          ),

          // CAMERA CONTROLS
          Row(
            children: [

              Expanded(
                child:
                    OutlinedButton.icon(
                  onPressed:
                      (_busy || _live)
                          ? null
                          : _prepareCamera,

                  icon:
                      const Icon(
                    Icons.camera_alt,
                  ),

                  label:
                      const Text(
                    'الكاميرا',
                  ),
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              Expanded(
                child:
                    OutlinedButton.icon(
                  onPressed:
                      _initialized
                          ? _switchCamera
                          : null,

                  icon:
                      const Icon(
                    Icons
                        .flip_camera_android,
                  ),

                  label:
                      const Text(
                    'تغيير',
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 8,
          ),

          // MICROPHONE
          SizedBox(
            width: double.infinity,

            child:
                OutlinedButton.icon(
              onPressed:
                  _initialized
                      ? _toggleMute
                      : null,

              icon: Icon(
                _muted
                    ? Icons.mic_off
                    : Icons.mic,
              ),

              label: Text(
                _muted
                    ? 'تشغيل الميكروفون'
                    : 'كتم الميكروفون',
              ),
            ),
          ),

          const SizedBox(
            height: 14,
          ),

          // GO LIVE / STOP
          SizedBox(
            height: 56,

            child:
                FilledButton.icon(
              onPressed: _busy
                  ? null
                  : (_live
                      ? _stopStreaming
                      : _startStreaming),

              icon: Icon(
                _live
                    ? Icons.stop
                    : Icons.live_tv,
              ),

              label: Text(
                _live
                    ? 'إيقاف البث'
                    : 'GO LIVE',

                style:
                    const TextStyle(
                  fontSize: 17,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
            ),
          ),

          const SizedBox(
            height: 20,
          ),

          const Text(
            'Stream v13',
            textAlign:
                TextAlign.center,

            style: TextStyle(
              color: Colors.white38,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
