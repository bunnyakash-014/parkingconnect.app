import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../providers/app_state.dart';
import '../../utils/app_theme.dart';

/// The public base URL for the QR-landing web page, served via
/// Firebase Hosting. Update this to your deployed hosting domain.
const String kQrBaseUrl = 'https://parking-scanner22.web.app/vehicle';

class QrScreen extends StatefulWidget {
  const QrScreen({super.key});

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final ScreenshotController _screenshotController = ScreenshotController();
  bool _saving = false;

  Future<void> _downloadQr(String qrId, String ownerName) async {
    setState(() => _saving = true);
    try {
      final image = await _screenshotController.capture(pixelRatio: 3.0);
      if (image == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/parkconnect_qr_$qrId.png');
      await file.writeAsBytes(image);
      if (mounted) {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: 'My ParkConnect QR code - print and place on your vehicle windshield.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // The QR encodes ONLY a URL containing the random qrId. No personal
    // data (name, phone, plate) is ever embedded in the QR itself.
    final qrData = '$kQrBaseUrl/${user.qrId}';

    return Scaffold(
      appBar: AppBar(title: const Text('My QR Code')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'Print this QR code and place it on your windshield or dashboard. '
              'Anyone who scans it can reach you without ever seeing your phone number.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Screenshot(
              controller: _screenshotController,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  children: [
                    QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      size: 220,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppTheme.primaryColor),
                      dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Colors.black),
                    ),
                    const SizedBox(height: 12),
                    const Icon(Icons.local_parking, color: AppTheme.primaryColor),
                    const SizedBox(height: 4),
                    Text('ParkConnect',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: Colors.black, fontWeight: FontWeight.bold)),
                    Text('Scan to contact vehicle owner',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.download),
                label: Text(_saving ? 'Preparing...' : 'Download / Print QR Code'),
                onPressed: _saving ? null : () => _downloadQr(user.qrId, user.name),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share QR Link'),
              onPressed: () => Share.share(qrData),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppTheme.primaryColor, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'This QR code is permanent. You never need to regenerate it, even after ending a parking session.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
