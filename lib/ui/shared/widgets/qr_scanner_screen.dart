import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';

class QrScannerScreen extends StatefulWidget {
  final String? title;
  final Future<({bool ok, String message, int? remaining})> Function(String code)? onContinuousScan;
  final int? initialRemaining;

  const QrScannerScreen({
    super.key,
    this.title,
    this.onContinuousScan,
    this.initialRemaining,
  });

  static Future<String?> open(BuildContext context, {String? title}) async {
    return await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(title: title),
      ),
    );
  }

  static Future<void> openContinuous(
    BuildContext context, {
    String? title,
    required Future<({bool ok, String message, int? remaining})> Function(String code) onScan,
    int? initialRemaining,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(
          title: title ?? AppStrings.t('مسح متواصل', 'Continuous Scan'),
          onContinuousScan: onScan,
          initialRemaining: initialRemaining,
        ),
      ),
    );
  }

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _controller;
  bool _hasScanned = false;

  // Continuous scan state
  bool get _isContinuous => widget.onContinuousScan != null;
  bool _isProcessing = false;
  final Map<String, DateTime> _recentScans = {};
  ({bool ok, String message})? _lastStatus;
  int? _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.initialRemaining;
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isContinuous && _hasScanned) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code != null && code.isNotEmpty) {
        if (_isContinuous) {
          _handleContinuousCode(code);
        } else {
          setState(() => _hasScanned = true);
          Navigator.of(context).pop(code);
        }
        break;
      }
    }
  }

  Future<void> _handleContinuousCode(String code) async {
    if (_isProcessing) return;

    final now = DateTime.now();
    final lastTime = _recentScans[code];
    if (lastTime != null && now.difference(lastTime) < const Duration(milliseconds: 2500)) {
      return;
    }

    _recentScans[code] = now;
    setState(() => _isProcessing = true);

    try {
      final result = await widget.onContinuousScan!(code);
      if (!mounted) return;
      setState(() {
        _lastStatus = (ok: result.ok, message: result.message);
        if (result.remaining != null) {
          _remaining = result.remaining;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lastStatus = (ok: false, message: AppStrings.t('حدث خطأ أثناء المعالجة', 'An error occurred while processing'));
      });
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _manualInputPrompt() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppStrings.t('إدخال الرمز يدوياً', 'Enter Code Manually'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16)),
        content: SingleChildScrollView(
          child: TextField(
            controller: textController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: AppStrings.t('اكتب رقم الشحنة أو الباركود...', 'Enter shipment number or barcode...'),
              hintStyle: GoogleFonts.cairo(fontSize: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            style: GoogleFonts.cairo(fontSize: 14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.t('إلغاء', 'Cancel'), style: GoogleFonts.cairo(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              final val = textController.text.trim();
              Navigator.pop(ctx);
              if (val.isNotEmpty) {
                if (_isContinuous) {
                  _handleContinuousCode(val);
                } else {
                  Navigator.of(context).pop(val);
                }
              }
            },
            child: Text(AppStrings.t('تأكيد', 'Confirm'), style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title ?? AppStrings.t('مسح الباركود / QR Code', 'Scan Barcode / QR Code'),
          style: GoogleFonts.cairo(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on, color: Colors.white),
            tooltip: AppStrings.t('تشغيل/إطفاء الفلاش', 'Toggle Flash'),
            onPressed: () => _controller.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch, color: Colors.white),
            tooltip: AppStrings.t('تبديل الكاميرا', 'Switch Camera'),
            onPressed: () => _controller.switchCamera(),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_outlined, color: Colors.white),
            tooltip: AppStrings.t('إدخال يدوي', 'Manual Input'),
            onPressed: _manualInputPrompt,
          ),
        ],
      ),
      body: Stack(
        alignment: Alignment.center,
        children: [
          MobileScanner(
            controller: _controller,
            fit: BoxFit.cover,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.camera_alt_outlined, size: 64, color: Colors.white54),
                      const SizedBox(height: 16),
                      Text(
                        AppStrings.t(
                          'تعذر تشغيل الكاميرا.\nيرجى منح إذن استخدام الكاميرا من إعدادات الهاتف.',
                          'Could not start camera.\nPlease grant camera permission in phone settings.',
                        ),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.edit, color: Colors.white),
                        label: Text(AppStrings.t('إدخال الرمز يدوياً', 'Enter Code Manually'), style: GoogleFonts.cairo(color: Colors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        onPressed: _manualInputPrompt,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Scan Overlay Window
          IgnorePointer(
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.primary, width: 3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      AppStrings.t(
                        'وجّه الكاميرا نحو باركود الشحنة أو رمز QR',
                        'Point the camera at the shipment barcode or QR code',
                      ),
                      style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
          ),

          if (_isContinuous) ...[
            if (_lastStatus != null)
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: (_lastStatus!.ok ? Colors.green.shade700 : Colors.red.shade700).withOpacity(0.92),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _lastStatus!.ok ? Icons.check_circle_outline : Icons.error_outline,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _lastStatus!.message,
                            style: GoogleFonts.cairo(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 24,
              left: 20,
              right: 20,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_remaining != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          AppStrings.t('المتبقي: $_remaining', 'Remaining: $_remaining'),
                          style: GoogleFonts.cairo(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.check, color: Colors.white),
                        label: Text(
                          AppStrings.t('تم / إغلاق', 'Done / Close'),
                          style: GoogleFonts.cairo(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
