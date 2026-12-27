import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/services/notification_service.dart';
import '../../auth/cubits/auth_cubit.dart';

class SplashVideoView extends StatefulWidget {
  const SplashVideoView({super.key});

  @override
  State<SplashVideoView> createState() => _SplashVideoViewState();
}

class _SplashVideoViewState extends State<SplashVideoView> {
  VideoPlayerController? _controller;
  bool _hasNavigated = false;
  Timer? _safetyTimer;
  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NotificationService().hasPendingPayload) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _proceed();
      });
      return;
    }
    if (_controller == null) {
      _initVideo();
    }
  }

  String _selectVideoAsset() {
    final mediaQuery = MediaQuery.of(context);
    final size = mediaQuery.size;
    final orientation = mediaQuery.orientation;

    if (orientation == Orientation.landscape) {
      return 'assets/videos/splash_landscape.mp4';
    } else {
      final ratio = size.height / (size.width > 0 ? size.width : 1);
      if (ratio < 1.35) {
        return 'assets/videos/splash_square.mp4';
      } else {
        return 'assets/videos/splash_portrait.mp4';
      }
    }
  }

  Future<void> _initVideo() async {
    final assetPath = _selectVideoAsset();
    final controller = VideoPlayerController.asset(assetPath);
    _controller = controller;

    try {
      await controller.initialize();
      if (!mounted) return;

      setState(() {
        _isInitialized = true;
      });

      controller.addListener(_videoListener);
      await controller.play();

      // Fallback safety timer matching video duration + 1s buffer
      final duration = controller.value.duration;
      final safetyDuration = duration > Duration.zero 
          ? duration + const Duration(milliseconds: 600) 
          : const Duration(seconds: 7);

      _safetyTimer = Timer(safetyDuration, _proceed);
    } catch (e) {
      debugPrint('Error playing splash video: $e');
      // If video initialization fails, navigate immediately
      _proceed();
    }
  }

  void _videoListener() {
    if (!mounted || _controller == null) return;
    final val = _controller!.value;
    if (val.isInitialized && val.position >= val.duration && val.duration > Duration.zero) {
      _proceed();
    }
  }

  void _proceed() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;

    _safetyTimer?.cancel();
    _controller?.removeListener(_videoListener);

    final authCubit = context.read<AuthCubit>();
    if (authCubit.state.isAuthenticated) {
      context.go(authCubit.state.homeRoute);
      if (NotificationService().hasPendingPayload) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          NotificationService().consumePendingNotification();
        });
      }
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.white,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video Player
            if (_isInitialized && _controller != null)
              SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _controller!.value.size.width,
                    height: _controller!.value.size.height,
                    child: VideoPlayer(_controller!),
                  ),
                ),
              )
            else
              Center(
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 140,
                  height: 140,
                  fit: BoxFit.contain,
                ),
              ),

            // Skip button
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _proceed,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.black.withOpacity(0.12),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Text(
                              'تخطي',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: Colors.black87,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
