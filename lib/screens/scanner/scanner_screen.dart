import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:http/http.dart' as http;
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../services/google_drive_sync_service.dart';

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

      final isYabissoQR = data['type'] == 'yabisso establishment';

      if (!isYabissoQR) {
        throw Exception('QR Code non reconnu');
      }

      final url = data['url'] as String?;
      final publicUrl = data['public_url'] as String?;
      final token = data['token'] as String?;

      if (url == null || token == null) {
        throw Exception('QR Code incomplet (url ou token manquant)');
      }

      // Test connection: try local first, then public
      String? workingUrl;
      
      // Test local (fast timeout)
      if (await _testConnection(url, token, isRemote: false)) {
        workingUrl = url;
      }
      // Test public (longer timeout for internet)
      else if (publicUrl != null && await _testConnection(publicUrl, token, isRemote: true)) {
        workingUrl = publicUrl;
      }
      // Retry local one more time (network may have been slow)
      else if (await _testConnection(url, token, isRemote: false)) {
        workingUrl = url;
      }
      // Retry public one more time
      else if (publicUrl != null && await _testConnection(publicUrl, token, isRemote: true)) {
        workingUrl = publicUrl;
      }
      else {
        // Save both URLs — sync service will keep trying
        workingUrl = publicUrl ?? url;
      }

      final establishment = Establishment(
        id: data['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: data['name'] ?? data['id'] ?? 'Etablissement',
        type: data['business_type'] ?? 'restaurant',
        address: data['address'],
        phone: data['phone'],
        url: url,
        publicUrl: publicUrl ?? workingUrl,
        token: token,
        port: data['port'] ?? 8081,
        publicKey: data['publicKey'],
        certificate: data['certificate'],
        connectedAt: DateTime.now(),
        storeId: data['store_id'],
      );

      await DatabaseHelper.instance.insertEstablishment(establishment);

      if (mounted) {
        final connectionType = workingUrl == url ? 'local' : 'Internet';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${establishment.name} connecte via $connectionType !'),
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

  Future<bool> _testConnection(String url, String token, {bool isRemote = false}) async {
    final timeout = isRemote
        ? const Duration(seconds: 12)
        : const Duration(seconds: 5);
    try {
      final response = await http.get(
        Uri.parse('$url/api/owner/ping'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(timeout);
      if (response.statusCode != 200) return false;
      
      // Check auth_valid if present in response
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final authValid = body['auth_valid'] as bool?;
      // If auth_valid is present, require it to be true
      return authValid ?? true;
    } catch (_) {
      return false;
    }
  }

  void _connectFirestore() {
    final shopIdController = TextEditingController();
    final nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cloud, color: Color(0xFFFBBC05), size: 24),
            SizedBox(width: 8),
            Text('Connexion Firebase'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Connectez-vous via Firestore pour une sync temps réel.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Nom de la boutique',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.store),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: shopIdController,
                decoration: const InputDecoration(
                  labelText: 'ID Boutique (Firestore)',
                  hintText: 'ex: ma_boutique_123',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key),
                ),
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
              final shopId = shopIdController.text.trim();
              final name = nameController.text.trim();
              if (shopId.isEmpty || name.isEmpty) return;
              Navigator.pop(ctx);

              final establishment = Establishment(
                id: shopId,
                name: name,
                type: 'boutique',
                url: null,
                publicUrl: null,
                token: 'firestore',
                port: 0,
                connectedAt: DateTime.now(),
              );

              await DatabaseHelper.instance.insertEstablishment(establishment);

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$name connecté via Firebase !'),
                    backgroundColor: const Color(0xFF1D9E75),
                  ),
                );
                context.go('/businesses');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFBBC05),
              foregroundColor: Colors.black,
            ),
            child: const Text('Connecter'),
          ),
        ],
      ),
    );
  }

  void _connectGoogleDrive() {
    final storeIdController = TextEditingController();
    final nameController = TextEditingController();
    bool _isSigningIn = false;
    bool _isSignedIn = GoogleDriveSyncService.instance.isSignedIn;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.folder, color: Color(0xFF4285F4), size: 24),
              SizedBox(width: 8),
              Text('Google Drive'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Synchronisez vos données via Google Drive.\nLa Kassa pousse les données, Proprio les lit automatiquement.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 16),
                if (!_isSignedIn) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isSigningIn ? null : () async {
                        setDialogState(() => _isSigningIn = true);
                        final success = await GoogleDriveSyncService.instance.signInWithGoogle();
                        setDialogState(() {
                          _isSigningIn = false;
                          _isSignedIn = success;
                        });
                        if (!success && mounted) {
                          final error = GoogleDriveSyncService.instance.lastSignInError;
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(error ?? 'Erreur de connexion Google'),
                              backgroundColor: AppColors.primaryRed,
                            ),
                          );
                        }
                      },
                      icon: _isSigningIn
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.account_circle),
                      label: Text(_isSigningIn ? 'Connexion...' : 'Se connecter avec Google'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4285F4),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 20),
                        SizedBox(width: 8),
                        Text('Connecté à Google Drive', style: TextStyle(color: Colors.green, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: storeIdController,
                  decoration: const InputDecoration(
                    labelText: 'ID Boutique (Kassa)',
                    hintText: 'ex: STORE_1234567890',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.store),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom de la boutique',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.business),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Entrez l\'ID Boutique affiché dans les paramètres de la Kassa.',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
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
              onPressed: !_isSignedIn ? null : () async {
                final storeId = storeIdController.text.trim();
                final name = nameController.text.trim();
                if (storeId.isEmpty || name.isEmpty) return;

                GoogleDriveSyncService.instance.setStoreId(storeId);

                final establishment = Establishment(
                  id: storeId,
                  name: name,
                  type: 'boutique',
                  url: null,
                  publicUrl: null,
                  token: 'gdrive',
                  port: 0,
                  connectedAt: DateTime.now(),
                );

                await DatabaseHelper.instance.insertEstablishment(establishment);

                if (mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$name connecté via Google Drive !'),
                      backgroundColor: const Color(0xFF4285F4),
                    ),
                  );
                  context.go('/businesses');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4285F4),
                foregroundColor: Colors.white,
              ),
              child: const Text('Connecter'),
            ),
          ],
        ),
      ),
    );
  }

  void _addManually() {
    final nameController = TextEditingController();
    final urlController = TextEditingController();
    final tokenController = TextEditingController();
    final typeController = TextEditingController(text: 'restaurant');
    final addressController = TextEditingController();
    final publicUrlController = TextEditingController();
    bool _isTesting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Connexion a distance'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connectez-vous a votre boutique depuis n\'importe ou.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom de l\'etablissement',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: 'restaurant',
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    border: OutlineInputBorder(),
                  ),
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
                    labelText: 'URL locale (optionnel)',
                    hintText: 'http://192.168.1.100:8081',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: publicUrlController,
                  decoration: const InputDecoration(
                    labelText: 'URL publique / Internet',
                    hintText: 'http://85.12.34.56:8081',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Entrez l\'IP publique ou le domaine de votre boutique pour vous connecter a distance.',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenController,
                  decoration: const InputDecoration(
                    labelText: 'Token de connexion',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressController,
                  decoration: const InputDecoration(
                    labelText: 'Adresse (optionnel)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isTesting ? null : () async {
                      final url = publicUrlController.text.isNotEmpty
                          ? publicUrlController.text
                          : urlController.text;
                      final token = tokenController.text;
                      if (url.isEmpty || token.isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('Entrez une URL et un token'),
                            backgroundColor: AppColors.primaryRed,
                          ),
                        );
                        return;
                      }
                      setDialogState(() => _isTesting = true);
                      final isRemote = !url.contains('192.168.')
                          && !url.contains('10.')
                          && !url.contains('172.16.') && !url.contains('172.17.')
                          && !url.contains('172.18.') && !url.contains('172.19.')
                          && !url.contains('172.2') && !url.contains('172.30.')
                          && !url.contains('172.31.')
                          && !url.contains('localhost') && !url.contains('127.0.0.1');
                      final ok = await _testConnection(url, token, isRemote: isRemote);
                      setDialogState(() => _isTesting = false);
                      if (mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(ok ? 'Connexion reussie !' : 'Echec de connexion'),
                            backgroundColor: ok ? AppColors.primaryGreen : AppColors.primaryRed,
                          ),
                        );
                      }
                    },
                    icon: _isTesting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_find, size: 18),
                    label: Text(_isTesting ? 'Test en cours...' : 'Tester la connexion'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryBlue,
                      side: const BorderSide(color: AppColors.primaryBlue),
                    ),
                  ),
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
                  publicUrl: publicUrlController.text.isNotEmpty ? publicUrlController.text : null,
                  token: tokenController.text.isNotEmpty ? tokenController.text : null,
                  connectedAt: DateTime.now(),
                );
                await DatabaseHelper.instance.insertEstablishment(est);
                if (mounted) {
                  Navigator.pop(ctx);
                  context.go('/businesses');
                }
              },
              child: const Text('Connecter'),
            ),
          ],
        ),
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
                  const SizedBox(height: 8),
                  const Text(
                    'Ou connectez-vous a distance',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: _addManually,
                        icon: const Icon(Icons.wifi, color: AppColors.primaryGreen),
                        label: const Text(
                          'WiFi / Internet',
                          style: TextStyle(color: AppColors.primaryGreen, fontSize: 14),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _connectGoogleDrive,
                        icon: const Icon(Icons.folder, color: Color(0xFF4285F4)),
                        label: const Text(
                          'Google Drive',
                          style: TextStyle(color: Color(0xFF4285F4), fontSize: 14),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _connectFirestore,
                        icon: const Icon(Icons.cloud, color: Color(0xFFFBBC05)),
                        label: const Text(
                          'Firebase',
                          style: TextStyle(color: Color(0xFFFBBC05), fontSize: 14),
                        ),
                      ),
                    ],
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
