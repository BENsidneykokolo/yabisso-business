import 'package:flutter/material.dart';

class UpgradeRequiredScreen extends StatelessWidget {
  const UpgradeRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D9E75).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.system_update_rounded, size: 40, color: const Color(0xFF1D9E75)),
              ),
              const SizedBox(height: 24),
              Text(
                'Mise à jour requise',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.grey[900]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Cette version de Yabisso Proprio n\'est plus supportée.',
                style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Veuillez installer la dernière version pour continuer.',
                style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // TODO: open Play Store or download link
                  },
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Mettre à jour maintenant'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D9E75),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: Colors.grey[600]),
                label: Text('Fermer', style: TextStyle(color: Colors.grey[600])),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
