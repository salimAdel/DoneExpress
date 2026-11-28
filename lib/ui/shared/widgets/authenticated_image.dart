import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../../../core/storage/local_storage.dart';
import '../../../core/theme/app_colors.dart';

/// Reusable in-memory cache for loaded image bytes to avoid duplicate fetches
final Map<String, Uint8List> _globalImageMemoryCache = {};

class AuthenticatedImageWidget extends StatefulWidget {
  final String? urlOrBase64;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final String? heroTag;
  final String? title;
  final bool enableZoomOnTap;

  const AuthenticatedImageWidget({
    super.key,
    required this.urlOrBase64,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.heroTag,
    this.title,
    this.enableZoomOnTap = true,
  });

  @override
  State<AuthenticatedImageWidget> createState() => _AuthenticatedImageWidgetState();
}

class _AuthenticatedImageWidgetState extends State<AuthenticatedImageWidget> {
  Uint8List? _imageBytes;
  bool _isLoading = false;
  String? _errorMessage;
  String? _resolvedUrl;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedImageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.urlOrBase64 != widget.urlOrBase64) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    final raw = widget.urlOrBase64?.trim();
    if (raw == null || raw.isEmpty) {
      if (mounted) {
        setState(() {
          _imageBytes = null;
          _isLoading = false;
          _errorMessage = null;
        });
      }
      return;
    }

    // 1. Check if it's base64 data
    final isHttp = raw.startsWith('http://') || raw.startsWith('https://');
    final isRelative = raw.startsWith('/');

    if (!isHttp && !isRelative) {
      // Treat as Base64
      try {
        String cleanBase64 = raw;
        if (cleanBase64.contains(',')) {
          cleanBase64 = cleanBase64.split(',').last;
        }
        final bytes = base64Decode(cleanBase64.trim());
        if (mounted) {
          setState(() {
            _imageBytes = bytes;
            _isLoading = false;
            _errorMessage = null;
          });
        }
        return;
      } catch (_) {
        // If Base64 decoding fails, fallback to network resolution
      }
    }

    // 2. Resolve network URL
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final baseUrl = await LocalStorage.getBaseUrl();
      final token = await LocalStorage.getToken();

      String fullUrl = raw;
      if (raw.startsWith('/')) {
        final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
        fullUrl = '$cleanBase$raw';
      }

      // Append token query param if available and not present
      Uri uri = Uri.parse(fullUrl);
      if (token != null && token.isNotEmpty && !uri.queryParameters.containsKey('token')) {
        final queryParams = Map<String, String>.from(uri.queryParameters);
        queryParams['token'] = token;
        uri = uri.replace(queryParameters: queryParams);
      }

      _resolvedUrl = uri.toString();

      // Check cache
      if (_globalImageMemoryCache.containsKey(_resolvedUrl)) {
        if (mounted) {
          setState(() {
            _imageBytes = _globalImageMemoryCache[_resolvedUrl];
            _isLoading = false;
            _errorMessage = null;
          });
        }
        return;
      }

      final headers = <String, String>{
        'Accept': 'image/*, */*',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
        headers['X-API-Key'] = token;
      }

      final response = await http.get(uri, headers: headers).timeout(
        const Duration(seconds: 25),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final bytes = response.bodyBytes;
        _globalImageMemoryCache[_resolvedUrl!] = bytes;
        if (mounted) {
          setState(() {
            _imageBytes = bytes;
            _isLoading = false;
            _errorMessage = null;
          });
        }
      } else if (response.statusCode == 401) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'انتهت صلاحية الجلسة، يرجى إعادة تسجيل الدخول';
          });
        }
      } else if (response.statusCode == 404) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'الصورة غير متوفرة أو تم حذفها';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'تعذر تحميل الصورة (${response.statusCode})';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'تعذر تحميل الصورة، تحقق من الاتصال';
        });
      }
    }
  }

  void _openFullScreenViewer(BuildContext context) {
    if (_imageBytes == null) return;

    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black87,
        pageBuilder: (context, _, __) {
          return FullScreenImageViewer(
            imageBytes: _imageBytes!,
            title: widget.title ?? 'عرض الصورة',
            heroTag: widget.heroTag,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content;

    if (_isLoading) {
      content = Container(
        width: widget.width,
        height: widget.height,
        color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(height: 8),
              Text(
                'جاري تحميل الصورة...',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    } else if (_errorMessage != null) {
      content = Container(
        width: widget.width,
        height: widget.height,
        color: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
        padding: const EdgeInsets.all(12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.broken_image_outlined, color: AppColors.error, size: 36),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(fontSize: 11, color: AppColors.error),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loadImage,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text('إعادة المحاولة', style: GoogleFonts.cairo(fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    } else if (_imageBytes != null) {
      Widget img = Image.memory(
        _imageBytes!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, __, ___) => Center(
          child: Icon(Icons.broken_image_outlined, color: Colors.grey.shade400, size: 36),
        ),
      );

      if (widget.heroTag != null) {
        img = Hero(tag: widget.heroTag!, child: img);
      }

      if (widget.enableZoomOnTap) {
        content = GestureDetector(
          onTap: () => _openFullScreenViewer(context),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              img,
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.zoom_in, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'اضغط للتكبير',
                        style: GoogleFonts.cairo(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      } else {
        content = img;
      }
    } else {
      content = Container(
        width: widget.width,
        height: widget.height,
        color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
        child: const Center(
          child: Icon(Icons.photo_outlined, color: Colors.grey, size: 40),
        ),
      );
    }

    if (widget.borderRadius != null) {
      content = ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }

    return content;
  }
}

class FullScreenImageViewer extends StatelessWidget {
  final Uint8List imageBytes;
  final String title;
  final String? heroTag;

  const FullScreenImageViewer({
    super.key,
    required this.imageBytes,
    required this.title,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    Widget imageWidget = Image.memory(
      imageBytes,
      fit: BoxFit.contain,
    );

    if (heroTag != null) {
      imageWidget = Hero(tag: heroTag!, child: imageWidget);
    }

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.95),
      appBar: AppBar(
        backgroundColor: Colors.black54,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          title,
          style: GoogleFonts.cairo(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: InteractiveViewer(
            panEnabled: true,
            minScale: 0.8,
            maxScale: 5.0,
            child: imageWidget,
          ),
        ),
      ),
    );
  }
}
