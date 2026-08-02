import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../services/sync_service.dart';

class RemoteControlScreen extends StatefulWidget {
  final String establishmentId;
  const RemoteControlScreen({super.key, required this.establishmentId});

  @override
  State<RemoteControlScreen> createState() => _RemoteControlScreenState();
}

class _RemoteControlScreenState extends State<RemoteControlScreen> {
  Establishment? _establishment;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadEstablishment();
  }

  Future<void> _loadEstablishment() async {
    final est = await DatabaseHelper.instance.getEstablishment(widget.establishmentId);
    if (mounted) setState(() => _establishment = est);
  }

  Future<void> _sendCommand(String command, Map<String, dynamic>? payload, String description) async {
    setState(() => _sending = true);

    final success = await SyncService.instance.sendCommand(
      widget.establishmentId,
      command,
      payload,
    );

    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '$description envoye !' : 'Echec de l\'envoi'),
          backgroundColor: success ? AppColors.primaryGreen : AppColors.primaryRed,
        ),
      );
    }
  }

  void _showConfirmDialog(String title, String message, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: const Text('Confirmer', style: TextStyle(color: AppColors.primaryGreen)),
          ),
        ],
      ),
    );
  }

  void _showAddProductDialog() {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    final stockController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ajouter un produit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nom')),
            const SizedBox(height: 12),
            TextField(controller: priceController, decoration: const InputDecoration(labelText: 'Prix'), keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            TextField(controller: stockController, decoration: const InputDecoration(labelText: 'Stock'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _sendCommand('add_product', {
                'name': nameController.text,
                'price': double.tryParse(priceController.text) ?? 0,
                'stock': int.tryParse(stockController.text) ?? 0,
              }, 'Ajout produit');
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _showMessageDialog() {
    final messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Envoyer un message'),
        content: TextField(
          controller: messageController,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Message aux employes'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _sendCommand('send_message', {'message': messageController.text}, 'Message');
            },
            child: const Text('Envoyer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Controle - ${_establishment?.name ?? ''}'),
      ),
      body: _sending
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.primaryGreen),
                  SizedBox(height: 16),
                  Text('Envoi en cours...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSectionHeader('Gestion Produits', Icons.inventory_2),
                _buildActionTile(
                  icon: Icons.add_circle,
                  title: 'Ajouter un produit',
                  subtitle: 'Ajouter un produit au catalogue',
                  color: AppColors.primaryGreen,
                  onTap: _showAddProductDialog,
                ),
                _buildActionTile(
                  icon: Icons.edit,
                  title: 'Modifier un prix',
                  subtitle: 'Changer le prix d\'un produit',
                  color: AppColors.primaryAmber,
                  onTap: () => _sendCommand('modify_price', null, 'Modification de prix'),
                ),
                _buildActionTile(
                  icon: Icons.restaurant_menu,
                  title: 'Modifier un menu',
                  subtitle: 'Mettre a jour le menu',
                  color: AppColors.primaryBlue,
                  onTap: () => _sendCommand('modify_menu', null, 'Modification menu'),
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Gestion Employes', Icons.people),
                _buildActionTile(
                  icon: Icons.person_add,
                  title: 'Ajouter un employe',
                  subtitle: 'Ajouter un nouveau membre',
                  color: AppColors.primaryGreen,
                  onTap: () => _sendCommand('add_employee', null, 'Ajout employe'),
                ),
                _buildActionTile(
                  icon: Icons.person_off,
                  title: 'Desactiver un employe',
                  subtitle: 'Suspendre un compte',
                  color: AppColors.primaryRed,
                  onTap: () => _showConfirmDialog(
                    'Desactiver un employe',
                    'Etes-vous sur de vouloir desactiver cet employe ?',
                    () => _sendCommand('deactivate_employee', null, 'Desactivation employe'),
                  ),
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Controle Caisse', Icons.point_of_sale),
                _buildActionTile(
                  icon: Icons.lock,
                  title: 'Bloquer une caisse',
                  subtitle: 'Empecher les transactions',
                  color: AppColors.primaryRed,
                  onTap: () => _showConfirmDialog(
                    'Bloquer la caisse',
                    'Voulez-vous vraiment bloquer cette caisse ?',
                    () => _sendCommand('block_register', null, 'Blocage caisse'),
                  ),
                ),
                _buildActionTile(
                  icon: Icons.lock_open,
                  title: 'Ouvrir / Fermer une caisse',
                  subtitle: 'Gerer l\'etat de la caisse',
                  color: AppColors.primaryGreen,
                  onTap: () => _sendCommand('toggle_register', null, 'Ouverture/Fermeture caisse'),
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Marketing', Icons.campaign),
                _buildActionTile(
                  icon: Icons.local_offer,
                  title: 'Lancer une promotion',
                  subtitle: 'Creer une offre speciale',
                  color: Colors.purple,
                  onTap: () => _sendCommand('create_promo', null, 'Promotion'),
                ),
                _buildActionTile(
                  icon: Icons.message,
                  title: 'Envoyer un message',
                  subtitle: 'Message aux employes',
                  color: AppColors.primaryBlue,
                  onTap: _showMessageDialog,
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Systeme', Icons.settings),
                _buildActionTile(
                  icon: Icons.sync,
                  title: 'Forcer la synchronisation',
                  subtitle: 'Synchroniser maintenant',
                  color: AppColors.primaryGreen,
                  onTap: () => _sendCommand('force_sync', null, 'Synchronisation'),
                ),
                _buildActionTile(
                  icon: Icons.backup,
                  title: 'Lancer une sauvegarde',
                  subtitle: 'Backup immediat des donnees',
                  color: AppColors.primaryBlue,
                  onTap: () => _sendCommand('backup', null, 'Sauvegarde'),
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryGreen),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryGreen)),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }
}
