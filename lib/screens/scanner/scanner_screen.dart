import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  MobileScannerController? _cameraController;
  bool _isProcessing = false;
  bool _isFlashOn = false;

  @override
  void initState() {
    super.initState();
    _cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode == null || barcode.rawValue == null) return;

    setState(() => _isProcessing = true);
    _processQRCode(barcode.rawValue!);
  }

  Future<void> _processQRCode(String rawData) async {
    try {
      final data = jsonDecode(rawData) as Map<String, dynamic>;

      final isYabissoQR = data['type'] == 'yabisso establishment' ||
          data['url'] != null;

      final establishment = Establishment(
        id: data['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: data['name'] ?? data['id'] ?? 'Etablissement',
        type: data['type'] ?? 'restaurant',
        address: data['address'],
        phone: data['phone'],
        url: data['url'],
        token: data['token'],
        port: data['port'] ?? 8081,
        publicKey: data['publicKey'],
        certificate: data['certificate'],
        connectedAt: DateTime.now(),
      );

      await DatabaseHelper.instance.insertEstablishment(establishment);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${establishment.name} connecte avec succes !'),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
        context.go('/businesses');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('QR Code invalide: $e'),
            backgroundColor: AppColors.primaryRed,
          ),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  void _addManually() {
    final nameController = TextEditingController();
    final urlController = TextEditingController();
    final tokenController = TextEditingController();
    final typeController = TextEditingController(text: 'restaurant');
    final addressController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ajouter manuellement'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom de l\'etablissement'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: 'restaurant',
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'restaurant', child: Text('Restaurant')),
                  DropdownMenuItem(value: 'hotel', child: Text('Hotel')),
                  DropdownMenuItem(value: 'boutique', child: Text('Boutique')),
                  DropdownMenuItem(value: 'pharmacie', child: Text('Pharmacie')),
                  DropdownMenuItem(value: 'bar', child: Text('Bar')),
                  DropdownMenuItem(value: 'supermarche', child: Text('Supermarche')),
                  DropdownMenuItem(value: 'ecole', child: Text('Ecole')),
                  DropdownMenuItem(value: 'hopital', child: Text('Hopital')),
                ],
                onChanged: (v) => typeController.text = v ?? 'restaurant',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlController,
                decoration: const InputDecoration(
                  labelText: 'URL du serveur',
                  hintText: 'http://192.168.1.100:8081',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tokenController,
                decoration: const InputDecoration(labelText: 'Token de connexion'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(labelText: 'Adresse (optionnel)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isEmpty) return;
              final est = Establishment(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                name: nameController.text,
                type: typeController.text,
                address: addressController.text.isNotEmpty ? addressController.text : null,
                url: urlController.text.isNotEmpty ? urlController.text : null,
                token: tokenController.text.isNotEmpty ? tokenController.text : null,
                connectedAt: DateTime.now(),
              );
              await DatabaseHelper.instance.insertEstablishment(est);
              if (mounted) {
                Navigator.pop(ctx);
                context.go('/businesses');
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner QR Code'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(_isFlashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () {
              _cameraController?.toggleTorch();
              setState(() => _isFlashOn = !_isFlashOn);
            },
          ),
        ],
      ),
      backgroundColor: Colors.black,
      body: Column(
        children: [
          Expanded(
            flex: 4,
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  controller: _cameraController!,
                  onDetect: _onDetect,
                ),
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.primaryGreen, width: 3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                if (_isProcessing)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: CircularProgressIndicator(color: AppColors.primaryGreen),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              width: double.infinity,
              color: Colors.black,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Alignez le QR Code dans le cadre',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: _addManually,
                    icon: const Icon(Icons.edit, color: AppColors.primaryGreen),
                    label: const Text(
                      'Ajouter manuellement',
                      style: TextStyle(color: AppColors.primaryGreen, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
