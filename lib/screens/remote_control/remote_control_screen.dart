import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/establishment.dart';
import '../../services/sync_service.dart';
import '../../services/google_drive_sync_service.dart';
import '../../widgets/app_logo.dart';

class RemoteControlScreen extends StatefulWidget {
  final String establishmentId;
  const RemoteControlScreen({super.key, required this.establishmentId});

  @override
  State<RemoteControlScreen> createState() => _RemoteControlScreenState();
}

class _RemoteControlScreenState extends State<RemoteControlScreen> {
  Establishment? _establishment;
  bool _sending = false;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _vendors = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadEstablishment();
    await _loadLists();
  }

  Future<void> _loadEstablishment() async {
    final est = await DatabaseHelper.instance.getEstablishment(widget.establishmentId);
    if (mounted) setState(() => _establishment = est);
  }

  Future<void> _loadLists() async {
    if (_establishment == null) return;
    if (_establishment!.token == 'gdrive') {
      final products = await GoogleDriveSyncService.instance.fetchProducts();
      final vendors = await GoogleDriveSyncService.instance.fetchVendors();
      if (mounted) setState(() { _products = products; _vendors = vendors; });
    } else {
      final products = await SyncService.instance.fetchProducts(_establishment!);
      final vendors = await SyncService.instance.fetchVendors(_establishment!);
      if (mounted) setState(() { _products = products; _vendors = vendors; });
    }
  }

  Future<void> _sendCommand(String command, Map<String, dynamic>? payload, String description) async {
    if (_establishment?.token == 'gdrive') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action requise depuis la Kassa. Les commandes a distance ne sont pas disponibles via Google Drive.'),
            backgroundColor: AppColors.primaryAmber,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }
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

  Future<void> _sendPost(String path, Map<String, dynamic> body, String description) async {
    if (_establishment?.token == 'gdrive') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action requise depuis la Kassa. Google Drive est en lecture seule.'),
            backgroundColor: AppColors.primaryAmber,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }
    setState(() => _sending = true);
    final success = await SyncService.instance.sendPost(widget.establishmentId, path, body);
    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '$description effectue !' : 'Echec'),
          backgroundColor: success ? AppColors.primaryGreen : AppColors.primaryRed,
        ),
      );
      if (success) _loadLists();
    }
  }

  Future<void> _sendPut(String path, Map<String, dynamic> body, String description) async {
    if (_establishment?.token == 'gdrive') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action requise depuis la Kassa. Google Drive est en lecture seule.'),
            backgroundColor: AppColors.primaryAmber,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }
    setState(() => _sending = true);
    final success = await SyncService.instance.sendPut(widget.establishmentId, path, body);
    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '$description effectue !' : 'Echec'),
          backgroundColor: success ? AppColors.primaryGreen : AppColors.primaryRed,
        ),
      );
      if (success) _loadLists();
    }
  }

  Future<void> _sendDelete(String path, String description) async {
    if (_establishment?.token == 'gdrive') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Action requise depuis la Kassa. Google Drive est en lecture seule.'),
            backgroundColor: AppColors.primaryAmber,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }
    setState(() => _sending = true);
    final success = await SyncService.instance.sendDelete(widget.establishmentId, path);
    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '$description effectue !' : 'Echec'),
          backgroundColor: success ? AppColors.primaryGreen : AppColors.primaryRed,
        ),
      );
      if (success) _loadLists();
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
            onPressed: () { Navigator.pop(ctx); onConfirm(); },
            child: const Text('Confirmer', style: TextStyle(color: AppColors.primaryRed)),
          ),
        ],
      ),
    );
  }

  // === PRODUCT DIALOGS ===
  void _showAddProductDialog() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '0');
    final alertCtrl = TextEditingController(text: '10');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ajouter un produit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nom *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Prix de vente *', border: OutlineInputBorder()), keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              TextField(controller: costCtrl, decoration: const InputDecoration(labelText: 'Prix d\'achat', border: OutlineInputBorder()), keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              TextField(controller: stockCtrl, decoration: const InputDecoration(labelText: 'Stock', border: OutlineInputBorder()), keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              TextField(controller: alertCtrl, decoration: const InputDecoration(labelText: 'Alerte stock min', border: OutlineInputBorder()), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isEmpty || priceCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              _sendPost('/api/owner/products', {
                'name': nameCtrl.text,
                'price': double.tryParse(priceCtrl.text) ?? 0,
                'cost_price': double.tryParse(costCtrl.text) ?? 0,
                'stock': int.tryParse(stockCtrl.text) ?? 0,
                'stock_alert': int.tryParse(alertCtrl.text) ?? 10,
              }, 'Ajout produit');
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _showModifyPriceDialog() {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun produit disponible'), backgroundColor: AppColors.primaryAmber),
      );
      return;
    }
    String? selectedId;
    final priceCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Modifier un prix'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedId,
                  decoration: const InputDecoration(labelText: 'Produit', border: OutlineInputBorder()),
                  items: _products.map((p) => DropdownMenuItem(
                    value: p['id'] as String,
                    child: Text('${p['name']} (${p['price']} FC)', overflow: TextOverflow.ellipsis),
                  )).toList(),
                  onChanged: (v) => setDialogState(() => selectedId = v),
                ),
                const SizedBox(height: 12),
                TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Nouveau prix *', border: OutlineInputBorder()), keyboardType: TextInputType.number),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            ElevatedButton(
              onPressed: () {
                if (selectedId == null || priceCtrl.text.isEmpty) return;
                Navigator.pop(ctx);
                _sendPut('/api/owner/products/$selectedId', {
                  'price': double.tryParse(priceCtrl.text) ?? 0,
                }, 'Prix modifie');
              },
              child: const Text('Modifier'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteProductDialog() {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun produit disponible'), backgroundColor: AppColors.primaryAmber),
      );
      return;
    }
    String? selectedId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Supprimer un produit'),
          content: DropdownButtonFormField<String>(
            value: selectedId,
            decoration: const InputDecoration(labelText: 'Produit', border: OutlineInputBorder()),
            items: _products.map((p) => DropdownMenuItem(
              value: p['id'] as String,
              child: Text(p['name'] as String, overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => setDialogState(() => selectedId = v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            TextButton(
              onPressed: () {
                if (selectedId == null) return;
                Navigator.pop(ctx);
                _sendDelete('/api/owner/products/$selectedId', 'Produit supprime');
              },
              child: const Text('Supprimer', style: TextStyle(color: AppColors.primaryRed)),
            ),
          ],
        ),
      ),
    );
  }

  // === VENDOR DIALOGS ===
  void _showAddVendorDialog() {
    final nameCtrl = TextEditingController();
    final roleCtrl = TextEditingController(text: 'vendeur');
    final pinCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ajouter un employe'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nom *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: 'vendeur',
                decoration: const InputDecoration(labelText: 'Role', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'vendeur', child: Text('Vendeur')),
                  DropdownMenuItem(value: 'caissier', child: Text('Caissier')),
                  DropdownMenuItem(value: 'manager', child: Text('Manager')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => roleCtrl.text = v ?? 'vendeur',
              ),
              const SizedBox(height: 12),
              TextField(controller: pinCtrl, decoration: const InputDecoration(labelText: 'PIN (4 chiffres)', border: OutlineInputBorder()), keyboardType: TextInputType.number, maxLength: 4),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              _sendPost('/api/owner/vendors', {
                'name': nameCtrl.text,
                'role': roleCtrl.text,
                'pin_hash': pinCtrl.text,
                'initials': nameCtrl.text.substring(0, nameCtrl.text.length.clamp(0, 2)).toUpperCase(),
              }, 'Ajout employe');
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _showDeactivateVendorDialog() {
    if (_vendors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun employe disponible'), backgroundColor: AppColors.primaryAmber),
      );
      return;
    }
    String? selectedId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Desactiver un employe'),
          content: DropdownButtonFormField<String>(
            value: selectedId,
            decoration: const InputDecoration(labelText: 'Employe', border: OutlineInputBorder()),
            items: _vendors.map((v) => DropdownMenuItem(
              value: v['id'] as String,
              child: Text('${v['name']} (${v['role']})'),
            )).toList(),
            onChanged: (v) => setDialogState(() => selectedId = v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            TextButton(
              onPressed: () {
                if (selectedId == null) return;
                Navigator.pop(ctx);
                _showConfirmDialog(
                  'Desactiver cet employe ?',
                  'L\'employe ne pourra plus se connecter.',
                  () => _sendDelete('/api/owner/vendors/$selectedId', 'Employe desactive'),
                );
              },
              child: const Text('Desactiver', style: TextStyle(color: AppColors.primaryRed)),
            ),
          ],
        ),
      ),
    );
  }

  // === EXPENSE DIALOG ===
  void _showAddExpenseDialog() {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'autre');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ajouter une depense'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountCtrl, decoration: const InputDecoration(labelText: 'Montant *', border: OutlineInputBorder()), keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: 'autre',
                decoration: const InputDecoration(labelText: 'Categorie', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'alimentation', child: Text('Alimentation')),
                  DropdownMenuItem(value: 'loyer', child: Text('Loyer')),
                  DropdownMenuItem(value: 'salaires', child: Text('Salaires')),
                  DropdownMenuItem(value: 'electricite', child: Text('Electricite')),
                  DropdownMenuItem(value: 'transport', child: Text('Transport')),
                  DropdownMenuItem(value: 'autre', child: Text('Autre')),
                ],
                onChanged: (v) => catCtrl.text = v ?? 'autre',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              if (descCtrl.text.isEmpty || amountCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              _sendPost('/api/owner/expenses', {
                'label': descCtrl.text,
                'amount': double.tryParse(amountCtrl.text) ?? 0,
                'category': catCtrl.text,
              }, 'Depense ajoutee');
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  // === MESSAGE DIALOG ===
  void _showMessageDialog() {
    final messageCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Envoyer un message'),
        content: TextField(
          controller: messageCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Message aux employes', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              if (messageCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              _sendCommand('send_message', {'message': messageCtrl.text}, 'Message');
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
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 26),
            const SizedBox(width: 8),
            Flexible(child: Text('Controle - ${_establishment?.name ?? ''}', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLists,
            tooltip: 'Actualiser les listes',
          ),
        ],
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
                  subtitle: 'Ajouter au catalogue',
                  color: AppColors.primaryGreen,
                  onTap: _showAddProductDialog,
                ),
                _buildActionTile(
                  icon: Icons.edit,
                  title: 'Modifier un prix',
                  subtitle: 'Changer le prix d\'un produit',
                  color: AppColors.primaryAmber,
                  onTap: _showModifyPriceDialog,
                ),
                _buildActionTile(
                  icon: Icons.delete_outline,
                  title: 'Supprimer un produit',
                  subtitle: 'Retirer du catalogue',
                  color: AppColors.primaryRed,
                  onTap: _showDeleteProductDialog,
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Gestion Employes', Icons.people),
                _buildActionTile(
                  icon: Icons.person_add,
                  title: 'Ajouter un employe',
                  subtitle: 'Nouveau membre de l\'equipe',
                  color: AppColors.primaryGreen,
                  onTap: _showAddVendorDialog,
                ),
                _buildActionTile(
                  icon: Icons.person_off,
                  title: 'Desactiver un employe',
                  subtitle: 'Suspendre un compte',
                  color: AppColors.primaryRed,
                  onTap: _showDeactivateVendorDialog,
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Finances', Icons.account_balance_wallet),
                _buildActionTile(
                  icon: Icons.receipt_long,
                  title: 'Ajouter une depense',
                  subtitle: 'Enregistrer une depense',
                  color: AppColors.primaryAmber,
                  onTap: _showAddExpenseDialog,
                ),
                const SizedBox(height: 16),
                _buildSectionHeader('Marketing', Icons.campaign),
                _buildActionTile(
                  icon: Icons.local_offer,
                  title: 'Lancer une promotion',
                  subtitle: 'Creer une offre speciale',
                  color: Colors.purple,
                  onTap: () {
                    final nameCtrl = TextEditingController();
                    final discountCtrl = TextEditingController();
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: const Text('Promotion'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nom de la promo', border: OutlineInputBorder())),
                            const SizedBox(height: 12),
                            TextField(controller: discountCtrl, decoration: const InputDecoration(labelText: 'Remise (%)', border: OutlineInputBorder()), keyboardType: TextInputType.number),
                          ],
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _sendCommand('create_promo', {'name': nameCtrl.text, 'discount': discountCtrl.text}, 'Promotion');
                            },
                            child: const Text('Lancer'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                _buildActionTile(
                  icon: Icons.chat,
                  title: 'Messages',
                  subtitle: 'Chat avec vos vendeurs',
                  color: AppColors.primaryBlue,
                  onTap: () {
                    context.push('/business/${widget.establishmentId}/chat');
                  },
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
                  subtitle: 'Backup immediat',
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
