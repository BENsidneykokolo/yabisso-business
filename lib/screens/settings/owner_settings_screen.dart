import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../services/pin_service.dart';
import '../../services/google_drive_sync_service.dart';

class OwnerSettingsScreen extends StatefulWidget {
  const OwnerSettingsScreen({super.key});

  @override
  State<OwnerSettingsScreen> createState() => _OwnerSettingsScreenState();
}

class _OwnerSettingsScreenState extends State<OwnerSettingsScreen> {
  String _ownerName = 'Proprietaire';
  String _syncFrequency = '5 min';
  bool _pinEnabled = false;

  // Google Drive diagnostic state
  String _gdStoreId = '';
  String _gdLastSync = '';
  bool _gdConnected = false;
  bool _gdHasSub = false;
  bool _gdSubValid = false;
  bool _gdSubUnlimited = false;
  String _gdSubPlan = '';
  bool _gdSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final pinEnabled = await PinService.isPinEnabled();
    if (mounted) {
      setState(() {
        _ownerName = prefs.getString('owner_name') ?? 'Proprietaire';
        _syncFrequency = prefs.getString('sync_frequency') ?? '5 min';
        _pinEnabled = pinEnabled;
        _gdStoreId = prefs.getString('gdrive_store_id') ?? '';
        _gdLastSync = prefs.getString('gdrive_last_sync') ?? '';
        _gdConnected = prefs.getBool('gdrive_connected') ?? false;
        _gdHasSub = prefs.getBool('gdrive_has_subscription') ?? false;
        _gdSubValid = prefs.getBool('gdrive_subscription_is_valid') ?? false;
        _gdSubUnlimited = prefs.getBool('gdrive_subscription_is_unlimited') ?? false;
        _gdSubPlan = prefs.getString('gdrive_subscription_plan') ?? '';
      });
    }
  }

  Future<void> _forceSyncNow() async {
    setState(() => _gdSyncing = true);
    await GoogleDriveSyncService.instance.syncNow();
    await _loadSettings();
    setState(() => _gdSyncing = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Synchronisation effectuee !'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('owner_name', _ownerName);
    await prefs.setString('sync_frequency', _syncFrequency);
  }

  void _showEditNameDialog() {
    final controller = TextEditingController(text: _ownerName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Nom du proprietaire'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Votre nom'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              setState(() => _ownerName = controller.text);
              _saveSettings();
              Navigator.pop(ctx);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  void _showSyncFrequencyDialog() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Frequence de synchronisation'),
        children: ['1 min', '5 min', '15 min', '30 min', '1 heure'].map((freq) {
          return SimpleDialogOption(
            onPressed: () {
              setState(() => _syncFrequency = freq);
              _saveSettings();
              Navigator.pop(ctx);
            },
            child: Row(
              children: [
                if (_syncFrequency == freq)
                  const Icon(Icons.check, color: AppColors.primaryGreen, size: 20)
                else
                  const SizedBox(width: 20),
                const SizedBox(width: 12),
                Text(freq),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showSetPinDialog() {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Définir un code PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Code PIN (4-6 chiffres)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Confirmer le code',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: AppColors.primaryRed, fontSize: 13)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            ElevatedButton(
              onPressed: () async {
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();
                if (pin.length < 4) {
                  setDialogState(() => error = 'Minimum 4 chiffres');
                  return;
                }
                if (pin != confirm) {
                  setDialogState(() => error = 'Les codes ne correspondent pas');
                  return;
                }
                await PinService.setPin(pin);
                if (context.mounted) {
                  Navigator.pop(ctx);
                  setState(() => _pinEnabled = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Code PIN activé !'),
                      backgroundColor: AppColors.primaryGreen,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              child: const Text('Activer', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePinDialog() {
    final oldController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Changer le code PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Code actuel',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Nouveau code',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Confirmer le nouveau code',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: AppColors.primaryRed, fontSize: 13)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            ElevatedButton(
              onPressed: () async {
                final oldPin = oldController.text.trim();
                final newPin = newController.text.trim();
                final confirm = confirmController.text.trim();
                final valid = await PinService.verifyPin(oldPin);
                if (!valid) {
                  setDialogState(() => error = 'Code actuel incorrect');
                  return;
                }
                if (newPin.length < 4) {
                  setDialogState(() => error = 'Minimum 4 chiffres');
                  return;
                }
                if (newPin != confirm) {
                  setDialogState(() => error = 'Les codes ne correspondent pas');
                  return;
                }
                await PinService.setPin(newPin);
                if (context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Code PIN changé !'),
                      backgroundColor: AppColors.primaryGreen,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGreen),
              child: const Text('Changer', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parametres')),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _buildSectionHeader('Profil'),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Nom'),
            subtitle: Text(_ownerName),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showEditNameDialog,
          ),
          const Divider(),
          _buildSectionHeader('Synchronisation'),
          ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Frequence'),
            subtitle: Text('Toutes les $_syncFrequency'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showSyncFrequencyDialog,
          ),
          const Divider(),
          _buildSectionHeader('Securite'),
          SwitchListTile(
            secondary: const Icon(Icons.lock, color: AppColors.primaryGreen),
            title: const Text('Code PIN'),
            subtitle: Text(_pinEnabled ? 'Actif - L\'application est verrouillée' : 'Inactif'),
            value: _pinEnabled,
            activeColor: AppColors.primaryGreen,
            onChanged: (value) async {
              if (value) {
                _showSetPinDialog();
              } else {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Désactiver le code PIN ?'),
                    content: const Text('L\'application ne sera plus protégée par un code PIN.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryRed),
                        child: const Text('Désactiver', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await PinService.togglePin(false);
                  setState(() => _pinEnabled = false);
                }
              }
            },
          ),
          if (_pinEnabled)
            ListTile(
              leading: const Icon(Icons.vpn_key, color: AppColors.primaryBlue),
              title: const Text('Changer le code PIN'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _showChangePinDialog,
            ),
          const Divider(),
          _buildSectionHeader('Sauvegarde'),
          const ListTile(
            leading: Icon(Icons.cloud_upload, color: AppColors.primaryGreen),
            title: Text('Google Drive'),
            subtitle: Text('Sauvegarde automatique'),
          ),
          const ListTile(
            leading: Icon(Icons.usb, color: AppColors.primaryBlue),
            title: Text('Cle USB'),
            subtitle: Text('Exporter vers cle USB'),
          ),
          const Divider(),
          _buildSectionHeader('Diagnostic Google Drive'),
          ListTile(
            leading: const Icon(Icons.store, color: AppColors.primaryBlue),
            title: const Text('Boutique (Store ID)'),
            subtitle: Text(_gdStoreId.isEmpty ? 'Non configure' : _gdStoreId),
          ),
          ListTile(
            leading: Icon(_gdConnected ? Icons.wifi : Icons.wifi_off, color: _gdConnected ? AppColors.primaryGreen : AppColors.primaryRed),
            title: const Text('Connexion Google Drive'),
            subtitle: Text(_gdConnected ? 'Connecte' : 'Deconnecte'),
          ),
          ListTile(
            leading: const Icon(Icons.sync, color: AppColors.primaryGreen),
            title: const Text('Derniere synchronisation'),
            subtitle: Text(_gdLastSync.isEmpty ? 'Jamais' : _gdLastSync),
            trailing: _gdSyncing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : ElevatedButton.icon(
                    onPressed: _forceSyncNow,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Sync'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                    ),
                  ),
          ),
          ListTile(
            leading: Icon(_gdHasSub ? Icons.check_circle : Icons.cancel, color: _gdHasSub ? AppColors.primaryGreen : AppColors.primaryRed),
            title: const Text('Abonnement'),
            subtitle: Text(_gdHasSub
                ? 'Actif (${_gdSubPlan.isEmpty ? "inconnu" : _gdSubPlan}) - Valide: $_gdSubValid - Illimite: $_gdSubUnlimited'
                : 'Inactif'),
          ),
          const Divider(),
          _buildSectionHeader('A propos'),
          const ListTile(
            leading: Icon(Icons.info),
            title: Text('Yabiso Business Dashboard'),
            subtitle: Text('Version 1.0.0'),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.grey[500],
          letterSpacing: 1,
        ),
      ),
    );
  }
}
