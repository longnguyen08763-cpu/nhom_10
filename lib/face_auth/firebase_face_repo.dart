import 'package:cloud_firestore/cloud_firestore.dart';

class FaceUserModel {
  final String id;
  final String fullName;
  final String dob;
  final String studentId;
  final List<double> vector;

  FaceUserModel({
    required this.id,
    required this.fullName,
    required this.dob,
    required this.studentId,
    required this.vector,
  });

  factory FaceUserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FaceUserModel(
      id: doc.id,
      fullName: data['fullName'] ?? '',
      dob: data['dob'] ?? '',
      studentId: data['studentId'] ?? '',
      vector: List<double>.from(
        (data['vector'] as List).map((e) => (e as num).toDouble()),
      ),
    );
  }
}

class FirebaseFaceRepo {
  final CollectionReference _usersRef = FirebaseFirestore.instance.collection(
    'users',
  );

  /// Đẩy hồ sơ + vector khuôn mặt lên Server
  Future<void> registerUser({
    required String fullName,
    required String dob,
    required String studentId,
    required List<double> vector,
  }) async {
    await _usersRef.add({
      'fullName': fullName.trim(),
      'dob': dob.trim(),
      'studentId': studentId.trim(),
      'vector': vector,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Tải toàn bộ danh sách khuôn mặt từ Server về để đối chiếu
  Future<List<FaceUserModel>> getAllUsers() async {
    final snapshot = await _usersRef.get();
    return snapshot.docs
        .map((doc) => FaceUserModel.fromFirestore(doc))
        .toList();
  }

  /// Xóa 1 hồ sơ khỏi Server (dùng để dọn dữ liệu trực tiếp trên app)
  Future<void> deleteUser(String docId) async {
    await _usersRef.doc(docId).delete();
  }
}
