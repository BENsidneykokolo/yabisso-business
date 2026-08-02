import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';

class OwnerSettingsScreen extends StatefulWidget {
  const OwnerSettingsScreen({super.key});

  @override
  State<OwnerSettingsScreen> createState() => _OwnerSettingsScreenState();
}

class _OwnerSettingsScreenState extends State<OwnerSettingsScreen> {
  String _ownerName = 'Proprietaire';
  String _syncFrequency = '5 min';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _ownerName = prefs.getString('owner_name') ?? 'Proprietaire';
        _syncFrequency = prefs.getString('sync_frequency') ?? '5 min';
      });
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
          ListTile(
            leading: const Icon(Icons.lock, color: AppColors.primaryGreen),
            title: const Text('Chiffrement des donnees'),
            subtitle: const Text('AES-256 active'),
            trailing: const Icon(Icons.check_circle, color: AppColors.primaryGreen),
          ),
          ListTile(
            leading: const Icon(Icons.vpn_key, color: AppColors.primaryBlue),
            title: const Text('Cles de securite'),
            subtitle: const Text('Generer de nouvelles cles'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Nouvelles cles generees !'),
                  backgroundColor: AppColors.primaryGreen,
                ),
              );
            },
          ),
          const Divider(),
          _buildSectionHeader('Sauvegarde'),
          ListTile(
            leading: const Icon(Icons.cloud_upload, color: AppColors.primaryGreen),
            title: const Text('Google Drive'),
            subtitle: const Text('Sauvegarde automatique'),
            trailing: const Icon(Icons.chevron_right),
          ),
          ListTile(
            leading: const Icon(Icons.usb, color: AppColors.primaryBlue),
            title: const Text('Cle USB'),
            subtitle: const Text('Exporter vers cle USB'),
            trailing: const Icon(Icons.chevron_right),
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
