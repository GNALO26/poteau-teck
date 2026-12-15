/// Modèles de la file de synchronisation.
///
/// Ces objets vivent dans des boîtes Hive dynamiques : aucune modification des
/// adaptateurs Hive existants n'est nécessaire.
library;

class SyncOperationRecord {
  const SyncOperationRecord({
    required this.id,
    required this.entity,
    required this.entityId,
    required this.action,
    required this.payload,
    required this.clientUpdatedAt,
    required this.createdAt,
    required this.sequence,
    required this.role,
    this.attempts = 0,
    this.lastError,
    this.status = 'pending',
  });

  final String id;
  final String entity;
  final String entityId;
  final String action;
  final Map<String, dynamic> payload;
  final String clientUpdatedAt;
  final String createdAt;
  final int sequence;
  final String role;
  final int attempts;
  final String? lastError;
  final String status;

  bool get isDead => status == 'dead';

  SyncOperationRecord copyWith({
    int? attempts,
    String? lastError,
    String? status,
  }) {
    return SyncOperationRecord(
      id: id,
      entity: entity,
      entityId: entityId,
      action: action,
      payload: payload,
      clientUpdatedAt: clientUpdatedAt,
      createdAt: createdAt,
      sequence: sequence,
      role: role,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'entity': entity,
        'entity_id': entityId,
        'action': action,
        'payload': payload,
        'client_updated_at': clientUpdatedAt,
        'created_at': createdAt,
        'sequence': sequence,
        'role': role,
        'attempts': attempts,
        'last_error': lastError,
        'status': status,
      };

  factory SyncOperationRecord.fromMap(Map<dynamic, dynamic> map) {
    return SyncOperationRecord(
      id: map['id'] as String,
      entity: map['entity'] as String,
      entityId: map['entity_id'] as String,
      action: map['action'] as String? ?? 'upsert',
      payload: Map<String, dynamic>.from(
        (map['payload'] as Map<dynamic, dynamic>?) ?? const <dynamic, dynamic>{},
      ),
      clientUpdatedAt: map['client_updated_at'] as String? ?? '',
      createdAt: map['created_at'] as String? ?? '',
      sequence: (map['sequence'] as num?)?.toInt() ?? 0,
      role: map['role'] as String? ?? 'owner',
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      lastError: map['last_error'] as String?,
      status: map['status'] as String? ?? 'pending',
    );
  }
}

class SyncEntityMeta {
  const SyncEntityMeta({
    required this.entity,
    required this.id,
    required this.updatedAt,
    this.hash,
    this.serverRevision,
    this.deleted = false,
  });

  final String entity;
  final String id;
  final String updatedAt;
  final String? hash;
  final int? serverRevision;
  final bool deleted;

  SyncEntityMeta copyWith({
    String? updatedAt,
    String? hash,
    int? serverRevision,
    bool? deleted,
  }) {
    return SyncEntityMeta(
      entity: entity,
      id: id,
      updatedAt: updatedAt ?? this.updatedAt,
      hash: hash ?? this.hash,
      serverRevision: serverRevision ?? this.serverRevision,
      deleted: deleted ?? this.deleted,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'entity': entity,
        'id': id,
        'updated_at': updatedAt,
        'hash': hash,
        'server_revision': serverRevision,
        'deleted': deleted,
      };

  factory SyncEntityMeta.fromMap(Map<dynamic, dynamic> map) {
    return SyncEntityMeta(
      entity: map['entity'] as String,
      id: map['id'] as String,
      updatedAt: map['updated_at'] as String? ?? '',
      hash: map['hash'] as String?,
      serverRevision: (map['server_revision'] as num?)?.toInt(),
      deleted: map['deleted'] == true,
    );
  }
}

class SyncConflictRecord {
  const SyncConflictRecord({
    required this.id,
    required this.type,
    required this.message,
    required this.detectedAt,
    this.entity,
    this.entityId,
    this.details = const <String, dynamic>{},
    this.resolved = false,
  });

  final String id;
  final String type;
  final String message;
  final String detectedAt;
  final String? entity;
  final String? entityId;
  final Map<String, dynamic> details;
  final bool resolved;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'type': type,
        'message': message,
        'detected_at': detectedAt,
        'entity': entity,
        'entity_id': entityId,
        'details': details,
        'resolved': resolved,
      };

  factory SyncConflictRecord.fromMap(Map<dynamic, dynamic> map) {
    return SyncConflictRecord(
      id: map['id'] as String,
      type: map['type'] as String? ?? 'unknown',
      message: map['message'] as String? ?? '',
      detectedAt: map['detected_at'] as String? ?? '',
      entity: map['entity'] as String?,
      entityId: map['entity_id'] as String?,
      details: Map<String, dynamic>.from(
        (map['details'] as Map<dynamic, dynamic>?) ?? const <dynamic, dynamic>{},
      ),
      resolved: map['resolved'] == true,
    );
  }
}

class SyncCodePolicy {
  const SyncCodePolicy({
    this.minLength = 4,
    this.maxLength = 8,
    this.mustChange = false,
  });

  final int minLength;
  final int maxLength;
  final bool mustChange;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'min_length': minLength,
        'max_length': maxLength,
        'must_change_code': mustChange,
      };

  factory SyncCodePolicy.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const SyncCodePolicy();
    return SyncCodePolicy(
      minLength: (map['min_length'] as num?)?.toInt() ?? 4,
      maxLength: (map['max_length'] as num?)?.toInt() ?? 8,
      mustChange: map['must_change_code'] == true,
    );
  }
}

class OfflineCode {
  const OfflineCode({
    this.id = '',
    required this.role,
    this.name = '',
    this.isActive = true,
    required this.salt,
    required this.hash,
    this.codeVersion = 1,
    this.mustChange = false,
    this.updatedAt,
  });

  final String id;
  final String role;
  final String name;
  final bool isActive;
  final String salt;
  final String hash;
  final int codeVersion;
  final bool mustChange;
  final String? updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'role': role,
        'name': name,
        'is_active': isActive,
        'offline_salt': salt,
        'offline_hash': hash,
        'code_version': codeVersion,
        'must_change_code': mustChange,
        'updated_at': updatedAt,
      };

  factory OfflineCode.fromMap(Map<dynamic, dynamic> map) {
    final String role = map['role'] as String? ?? 'employee';
    return OfflineCode(
      id: (map['id'] as String?)?.trim().isNotEmpty == true
          ? map['id'] as String
          : role,
      role: role,
      name: map['name'] as String? ?? '',
      isActive: map['is_active'] != false,
      salt: map['offline_salt'] as String? ?? '',
      hash: map['offline_hash'] as String? ?? '',
      codeVersion: (map['code_version'] as num?)?.toInt() ?? 1,
      mustChange: map['must_change_code'] == true,
      updatedAt: map['updated_at'] as String?,
    );
  }
}

class SyncReport {
  const SyncReport({
    this.success = true,
    this.needsLogin = false,
    this.disabled = false,
    this.error,
    this.pushed = 0,
    this.pulled = 0,
    this.conflicts = 0,
  });

  final bool success;
  final bool needsLogin;
  final bool disabled;
  final String? error;
  final int pushed;
  final int pulled;
  final int conflicts;

  static const SyncReport disabledReport = SyncReport(disabled: true);
  static const SyncReport needsLoginReport = SyncReport(needsLogin: true);

  SyncReport copyWith({
    bool? success,
    bool? needsLogin,
    bool? disabled,
    String? error,
    int? pushed,
    int? pulled,
    int? conflicts,
  }) {
    return SyncReport(
      success: success ?? this.success,
      needsLogin: needsLogin ?? this.needsLogin,
      disabled: disabled ?? this.disabled,
      error: error ?? this.error,
      pushed: pushed ?? this.pushed,
      pulled: pulled ?? this.pulled,
      conflicts: conflicts ?? this.conflicts,
    );
  }
}
