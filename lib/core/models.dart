enum DevicePlatform { android, ios, other }

DevicePlatform platformFromName(String? value) {
  switch (value) {
    case 'android':
      return DevicePlatform.android;
    case 'ios':
      return DevicePlatform.ios;
    default:
      return DevicePlatform.other;
  }
}

String platformName(DevicePlatform p) => switch (p) {
      DevicePlatform.android => 'android',
      DevicePlatform.ios => 'ios',
      DevicePlatform.other => 'other',
    };

class Peer {
  Peer({
    required this.id,
    required this.name,
    required this.address,
    required this.port,
    required this.platform,
    required this.lastSeen,
  });

  final String id;
  final String name;
  final String address;
  final int port;
  final DevicePlatform platform;
  final DateTime lastSeen;

  bool get isAlive =>
      DateTime.now().difference(lastSeen) < const Duration(seconds: 10);

  factory Peer.fromBeacon(Map<String, dynamic> json, String address) => Peer(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Device',
        address: address,
        port: (json['port'] as num?)?.toInt() ?? 0,
        platform: platformFromName(json['platform'] as String?),
        lastSeen: DateTime.now(),
      );

  Map<String, dynamic> toBeacon({required String appId, required int version}) =>
      {
        'app': appId,
        'v': version,
        'id': id,
        'name': name,
        'port': port,
        'platform': platformName(platform),
      };

  Peer touching(DateTime at) => Peer(
        id: id,
        name: name,
        address: address,
        port: port,
        platform: platform,
        lastSeen: at,
      );
}

enum TransferDirection { outgoing, incoming }

enum TransferStatus { queued, running, done, failed, canceled }

class TransferTask {
  TransferTask({
    required this.id,
    required this.peerName,
    required this.fileName,
    required this.size,
    required this.direction,
    this.status = TransferStatus.queued,
    this.transferred = 0,
    this.error,
    DateTime? startedAt,
  }) : startedAt = startedAt ?? DateTime.now();

  final String id;
  final String peerName;
  final String fileName;
  final int size;
  final TransferDirection direction;
  TransferStatus status;
  int transferred;
  String? error;
  final DateTime startedAt;
  double bytesPerSecond = 0;

  bool get isActive =>
      status == TransferStatus.running || status == TransferStatus.queued;

  double get progress {
    if (size <= 0) return status == TransferStatus.done ? 1 : 0;
    return (transferred / size).clamp(0.0, 1.0);
  }

  String get signature => '$id|$direction|$fileName|$size|$status';

  Map<String, dynamic> toJson() => {
        'id': id,
        'peer': peerName,
        'name': fileName,
        'size': size,
        'dir': direction.name,
        'status': status.name,
        'at': startedAt.toIso8601String(),
      };

  factory TransferTask.fromJson(Map<String, dynamic> json) => TransferTask(
        id: (json['id'] as String?) ?? '',
        peerName: (json['peer'] as String?) ?? '',
        fileName: (json['name'] as String?) ?? '',
        size: (json['size'] as num?)?.toInt() ?? 0,
        direction: json['dir'] == 'incoming'
            ? TransferDirection.incoming
            : TransferDirection.outgoing,
        status: TransferStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => TransferStatus.done,
        ),
        transferred: (json['size'] as num?)?.toInt() ?? 0,
        startedAt: DateTime.tryParse('${json['at']}'),
      );
}

class SharedItem {
  const SharedItem({
    required this.id,
    required this.name,
    required this.size,
    required this.path,
  });

  final String id;
  final String name;
  final int size;
  final String path;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'size': size, 'path': path};

  factory SharedItem.fromJson(Map<String, dynamic> json) => SharedItem(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        size: (json['size'] as num?)?.toInt() ?? 0,
        path: (json['path'] as String?) ?? '',
      );
}

class ReceivedItem {
  const ReceivedItem({
    required this.id,
    required this.name,
    required this.size,
    required this.path,
    required this.from,
    required this.at,
  });

  final String id;
  final String name;
  final int size;
  final String path;
  final String from;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'path': path,
        'from': from,
        'at': at.toIso8601String(),
      };

  factory ReceivedItem.fromJson(Map<String, dynamic> json) => ReceivedItem(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        size: (json['size'] as num?)?.toInt() ?? 0,
        path: (json['path'] as String?) ?? '',
        from: (json['from'] as String?) ?? '',
        at: DateTime.tryParse('${json['at']}') ?? DateTime.now(),
      );
}

class AppSettings {
  AppSettings({
    required this.deviceName,
    this.arabic = false,
    this.port = 45213,
    this.rememberPeers = true,
  });

  String deviceName;
  bool arabic;
  int port;
  bool rememberPeers;

  Map<String, dynamic> toJson() => {
        'deviceName': deviceName,
        'arabic': arabic,
        'port': port,
        'rememberPeers': rememberPeers,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        deviceName: (json['deviceName'] as String?) ?? 'Fileshare',
        arabic: (json['arabic'] as bool?) ?? false,
        port: (json['port'] as num?)?.toInt() ?? 45213,
        rememberPeers: (json['rememberPeers'] as bool?) ?? true,
      );
}

class RemoteInfo {
  const RemoteInfo({
    required this.deviceId,
    required this.name,
    required this.platform,
    required this.codeRequired,
  });

  final String deviceId;
  final String name;
  final DevicePlatform platform;
  final bool codeRequired;

  factory RemoteInfo.fromJson(Map<String, dynamic> json) => RemoteInfo(
        deviceId: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Device',
        platform: platformFromName(json['platform'] as String?),
        codeRequired: (json['codeRequired'] as bool?) ?? true,
      );
}
