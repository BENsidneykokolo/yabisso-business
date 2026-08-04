class Establishment {
  final String id;
  final String name;
  final String type;
  final String? address;
  final String? phone;
  final String? url;
  final String? publicUrl;
  final String? token;
  final int port;
  final String? publicKey;
  final String? privateKey;
  final String? certificate;
  final DateTime connectedAt;
  final bool isActive;
  final Map<String, dynamic>? lastSyncData;

  Establishment({
    required this.id,
    required this.name,
    required this.type,
    this.address,
    this.phone,
    this.url,
    this.publicUrl,
    this.token,
    this.port = 8081,
    this.publicKey,
    this.privateKey,
    this.certificate,
    required this.connectedAt,
    this.isActive = true,
    this.lastSyncData,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'address': address,
      'phone': phone,
      'url': url,
      'publicUrl': publicUrl,
      'token': token,
      'port': port,
      'publicKey': publicKey,
      'privateKey': privateKey,
      'certificate': certificate,
      'connectedAt': connectedAt.toIso8601String(),
      'isActive': isActive ? 1 : 0,
      'lastSyncData': lastSyncData != null ? _mapToString(lastSyncData!) : null,
    };
  }

  factory Establishment.fromMap(Map<String, dynamic> map) {
    return Establishment(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      type: map['type'] ?? 'restaurant',
      address: map['address'],
      phone: map['phone'],
      url: map['url'],
      publicUrl: map['publicUrl'],
      token: map['token'],
      port: map['port'] ?? 8081,
      publicKey: map['publicKey'],
      privateKey: map['privateKey'],
      certificate: map['certificate'],
      connectedAt: DateTime.parse(map['connectedAt'] ?? DateTime.now().toIso8601String()),
      isActive: (map['isActive'] ?? 1) == 1,
      lastSyncData: map['lastSyncData'] != null ? _stringToMap(map['lastSyncData']) : null,
    );
  }

  static String _mapToString(Map<String, dynamic> map) {
    return map.entries.map((e) => '${e.key}=${e.value}').join('|');
  }

  static Map<String, dynamic> _stringToMap(String str) {
    final map = <String, dynamic>{};
    for (final entry in str.split('|')) {
      final parts = entry.split('=');
      if (parts.length == 2) {
        map[parts[0]] = parts[1];
      }
    }
    return map;
  }

  Establishment copyWith({
    String? id,
    String? name,
    String? type,
    String? address,
    String? phone,
    String? url,
    String? publicUrl,
    String? token,
    int? port,
    String? publicKey,
    String? privateKey,
    String? certificate,
    DateTime? connectedAt,
    bool? isActive,
    Map<String, dynamic>? lastSyncData,
  }) {
    return Establishment(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      url: url ?? this.url,
      publicUrl: publicUrl ?? this.publicUrl,
      token: token ?? this.token,
      port: port ?? this.port,
      publicKey: publicKey ?? this.publicKey,
      privateKey: privateKey ?? this.privateKey,
      certificate: certificate ?? this.certificate,
      connectedAt: connectedAt ?? this.connectedAt,
      isActive: isActive ?? this.isActive,
      lastSyncData: lastSyncData ?? this.lastSyncData,
    );
  }

  String get typeIcon {
    switch (type.toLowerCase()) {
      case 'restaurant': return '🍽️';
      case 'hotel': return '🏨';
      case 'boutique': return '👗';
      case 'pharmacie': return '💊';
      case 'ecole': return '🎓';
      case 'hopital': return '🏥';
      case 'bar': return '🍸';
      case 'supermarche': return '🛒';
      default: return '🏢';
    }
  }
}
