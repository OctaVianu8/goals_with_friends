import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

class FileService {
  static final FileService instance = FileService._();
  FileService._();

  final ImagePicker _picker = ImagePicker();

  /// Pick an image from camera or gallery
  Future<File?> pickImage({bool fromCamera = false}) async {
    final XFile? xfile = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 70,
    );
    
    if (xfile == null) return null;
    return File(xfile.path);
  }

  /// Pick a video from camera or gallery
  Future<File?> pickVideo({bool fromCamera = false}) async {
    final XFile? xfile = await _picker.pickVideo(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxDuration: const Duration(minutes: 2),
    );
    
    if (xfile == null) return null;
    return File(xfile.path);
  }

  /// Save proof file to app documents directory
  Future<String> saveProofFile({
    required File file,
    required String goalId,
    required DateTime date,
  }) async {
    final appDir = await getApplicationDocumentsDirectory();
    final proofDir = Directory(path.join(appDir.path, 'proofs'));
    
    if (!await proofDir.exists()) {
      await proofDir.create(recursive: true);
    }
    
    final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final extension = path.extension(file.path);
    final fileName = '${goalId}_$dateStr$extension';
    final savedPath = path.join(proofDir.path, fileName);
    
    await file.copy(savedPath);
    
    return savedPath;
  }

  /// Delete a proof file
  Future<void> deleteProofFile(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Check if a proof file exists
  Future<bool> proofExists(String filePath) async {
    return File(filePath).exists();
  }

  /// Get the proofs directory
  Future<Directory> getProofsDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    return Directory(path.join(appDir.path, 'proofs'));
  }
}
