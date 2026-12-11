import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreServiceException implements Exception {
  const FirestoreServiceException(this.code, [this.message]);

  static const timeout = 'timeout';

  final String code;
  final String? message;

  @override
  String toString() => 'FirestoreServiceException($code, $message)';
}

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const requestTimeout = Duration(seconds: 10);

  static void configure() {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
  }

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.collection('users').doc(uid);

  Future<Map<String, Object?>?> readUser(String uid) => _guard(() async {
    final snapshot = await _user(uid)
        .get(const GetOptions(source: Source.server));
    return snapshot.data();
  });

  Future<void> createUser(String uid, Map<String, Object?> data) =>
      _guard(() => _user(uid).set(data));

  Future<void> mergeUser(String uid, Map<String, Object?> data) =>
      _guard(() => _user(uid).set(data, SetOptions(merge: true)));

  Future<void> upsertDevice(
    String uid,
    String deviceId, {
    required Map<String, Object?> fields,
    required Map<String, Object?> createOnlyFields,
  }) => _guard(() async {
    final device = _user(uid).collection('devices').doc(deviceId);
    final existing = await device.get(const GetOptions(source: Source.server));
    if (existing.exists) {
      await device.update(fields);
    } else {
      await device.set({...fields, ...createOnlyFields});
    }
  });

  static const connectionTimeout = Duration(seconds: 5);
  static const permissionDenied = 'permission-denied';

  Future<bool> isOnline() async {
    try {
      await _firestore
          .collection('connection')
          .doc('check')
          .get(const GetOptions(source: Source.server))
          .timeout(connectionTimeout);
      return true;
    } on TimeoutException {
      return false;
    } on FirebaseException catch (error) {
      return error.code == permissionDenied;
    }
  }

  DocumentReference<Map<String, dynamic>> _session(String uid, String id) =>
      _user(uid).collection('focusSessions').doc(id);

  Future<bool> sessionExists(String uid, String id) => _guard(() async {
    final snapshot = await _session(
      uid,
      id,
    ).get(const GetOptions(source: Source.server));
    return snapshot.exists;
  });

  Future<List<({String id, Map<String, Object?> data})>> sessions(String uid) =>
      _guard(() async {
        final snapshot = await _user(uid)
            .collection('focusSessions')
            .get(const GetOptions(source: Source.server));
        return [
          for (final doc in snapshot.docs) (id: doc.id, data: doc.data()),
        ];
      });

  Future<void> createSession(
    String uid,
    String id,
    Map<String, Object?> data,
  ) => _guard(() => _session(uid, id).set(data));

  static const _batchLimit = 450;

  Future<void> deleteUserData(String uid) async {
    await _guard(_firestore.waitForPendingWrites);
    for (final name in const ['focusSessions', 'devices']) {
      await _deleteCollection(_user(uid).collection(name));
    }
    await _guard(() => _user(uid).delete());
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final docs = await _guard(() async {
        final snapshot = await collection
            .limit(_batchLimit)
            .get(const GetOptions(source: Source.server));
        return snapshot.docs;
      });
      if (docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in docs) {
        batch.delete(doc.reference);
      }
      await _guard(batch.commit);
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(requestTimeout);
    } on TimeoutException {
      throw const FirestoreServiceException(FirestoreServiceException.timeout);
    } on FirebaseException catch (error) {
      throw FirestoreServiceException(error.code, error.message);
    }
  }
}
