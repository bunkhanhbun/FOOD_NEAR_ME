import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        _searchQuery = '';
      }
    });
  }

  Future<void> _openCreatePostSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _PostEditorSheet(
          title: 'Đăng bài mới',
          submitLabel: 'Đăng bài',
          onSubmit: (content, imageUrl, imageFile) =>
              _createPost(content, imageUrl, imageFile),
        );
      },
    );
  }

  Future<void> _openEditPostSheet({
    required String postId,
    required String oldContent,
    required String oldImageUrl,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _PostEditorSheet(
          title: 'Sửa bài viết',
          submitLabel: 'Lưu thay đổi',
          initialContent: oldContent,
          initialImageUrl: oldImageUrl,
          onSubmit: (content, imageUrl, imageFile) =>
              _updatePost(postId, content, imageUrl, imageFile),
        );
      },
    );
  }

  Future<String> _uploadPostImage(File imageFile) async {
    final fileName = imageFile.path.split(Platform.pathSeparator).last;
    return ref.read(apiDataSourceProvider).uploadImage(
      imageFile.path,
      fileName,
      folder: 'posts',
    );
  }

  Future<bool> _createPost(
      String content, String imageUrl, File? imageFile) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final appUser = ref.read(currentUserProvider).valueOrNull;

    if (firebaseUser == null) {
      _showMessage('Bạn cần đăng nhập để đăng bài');
      return false;
    }

    try {
      final finalImageUrl =
      imageFile != null ? await _uploadPostImage(imageFile) : imageUrl;

      await FirebaseFirestore.instance.collection('posts').add({
        'userId': firebaseUser.uid,
        'userName': appUser?.displayName.trim().isNotEmpty == true
            ? appUser!.displayName.trim()
            : 'Người dùng',
        'content': content,
        'imageUrl': finalImageUrl,
        'restaurantId': '',
        'restaurantName': '',
        'likeCount': 0,
        'commentCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _showMessage('Đăng bài thành công');
      return true;
    } catch (e) {
      _showMessage('Không đăng được bài: $e');
      return false;
    }
  }

  Future<bool> _updatePost(
      String postId, String content, String imageUrl, File? imageFile) async {
    try {
      final finalImageUrl =
      imageFile != null ? await _uploadPostImage(imageFile) : imageUrl;

      await FirebaseFirestore.instance.collection('posts').doc(postId).update({
        'content': content,
        'imageUrl': finalImageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _showMessage('Đã cập nhật bài viết');
      return true;
    } catch (e) {
      _showMessage('Không sửa được bài viết: $e');
      return false;
    }
  }

  Future<void> _toggleLike(String postId) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      _showMessage('Bạn cần đăng nhập để thích bài viết');
      return;
    }

    final uid = firebaseUser.uid;
    final likeId = '${postId}_$uid';
    final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);
    final likeRef =
    FirebaseFirestore.instance.collection('post_likes').doc(likeId);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final postSnap = await transaction.get(postRef);
        final likeSnap = await transaction.get(likeRef);

        if (!postSnap.exists) {
          throw Exception('Bài viết không tồn tại');
        }

        final data = postSnap.data() as Map<String, dynamic>? ?? {};
        final currentLikeCount = (data['likeCount'] ?? 0) as num;

        if (likeSnap.exists) {
          transaction.delete(likeRef);
          transaction.update(postRef, {
            'likeCount':
            currentLikeCount.toInt() > 0 ? FieldValue.increment(-1) : 0,
          });
        } else {
          transaction.set(likeRef, {
            'postId': postId,
            'userId': uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
          transaction.update(postRef, {
            'likeCount': FieldValue.increment(1),
          });
        }
      });
    } catch (e) {
      _showMessage('Không thể cập nhật lượt thích: $e');
    }
  }

  Future<void> _openCommentsSheet(String postId, bool isAdmin) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _CommentsSheet(
          postId: postId,
          isAdmin: isAdmin,
          onAddComment: (content) => _addComment(postId, content),
          onDeleteComment: (commentId) => _deleteComment(postId, commentId),
        );
      },
    );
  }

  Future<bool> _addComment(String postId, String content) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final appUser = ref.read(currentUserProvider).valueOrNull;

    if (firebaseUser == null) {
      _showMessage('Bạn cần đăng nhập để bình luận');
      return false;
    }

    try {
      final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);
      final commentRef =
      FirebaseFirestore.instance.collection('comments').doc();

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final postSnap = await transaction.get(postRef);
        if (!postSnap.exists) {
          throw Exception('Bài viết không tồn tại');
        }

        transaction.set(commentRef, {
          'postId': postId,
          'userId': firebaseUser.uid,
          'userName': appUser?.displayName.trim().isNotEmpty == true
              ? appUser!.displayName.trim()
              : 'Người dùng',
          'content': content,
          'createdAt': FieldValue.serverTimestamp(),
        });

        transaction.update(postRef, {
          'commentCount': FieldValue.increment(1),
        });
      });

      return true;
    } catch (e) {
      _showMessage('Không gửi được bình luận: $e');
      return false;
    }
  }

  Future<void> _deleteComment(String postId, String commentId) async {
    try {
      final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);
      final commentRef =
      FirebaseFirestore.instance.collection('comments').doc(commentId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final postSnap = await transaction.get(postRef);
        final commentSnap = await transaction.get(commentRef);

        if (!commentSnap.exists) return;

        final postData = postSnap.data() as Map<String, dynamic>? ?? {};
        final currentCount = (postData['commentCount'] ?? 0) as num;

        transaction.delete(commentRef);
        if (postSnap.exists) {
          transaction.update(postRef, {
            'commentCount':
            currentCount.toInt() > 0 ? FieldValue.increment(-1) : 0,
          });
        }
      });

      _showMessage('Đã xóa bình luận');
    } catch (e) {
      _showMessage('Không xóa được bình luận: $e');
    }
  }

  Future<void> _deletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bài viết?'),
        content: const Text(
            'Bài viết sẽ bị xóa vĩnh viễn. Bạn chắc chắn muốn xóa không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('posts').doc(postId).delete();
      _showMessage('Đã xóa bài viết');
    } catch (e) {
      _showMessage('Không xóa được bài viết: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firebaseUser = ref.watch(currentFirebaseUserProvider);
    final currentUid = firebaseUser?.uid;
    final appUser = ref.watch(currentUserProvider).valueOrNull;
    final isAdmin = (appUser?.role.name == 'admin') ||
        (firebaseUser?.email?.toLowerCase().trim() == 'admin@foodnearme.com');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: _isSearching
            ? TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (value) {
            setState(() => _searchQuery = value.trim().toLowerCase());
          },
          decoration: InputDecoration(
            hintText: 'Tìm bài viết, món ăn, người đăng...',
            border: InputBorder.none,
            hintStyle: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
              icon: const Icon(Icons.clear_rounded, size: 18),
              onPressed: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            )
                : null,
          ),
        )
            : const Text('Cộng đồng'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: _isSearching ? 'Đóng tìm kiếm' : 'Tìm kiếm bài viết',
            onPressed: _toggleSearch,
            icon: Icon(
              _isSearching ? Icons.close_rounded : Icons.search_rounded,
            ),
          ),
          if (!_isSearching)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                onPressed: _openCreatePostSheet,
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Đăng bài'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _openCreatePostSheet,
        child: const Icon(Icons.add_rounded),
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Không tải được bài viết.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          );
        }

        final allPosts = snapshot.data?.docs ?? [];
        final posts = _searchQuery.isEmpty
            ? allPosts
            : allPosts.where((doc) {
          final data = doc.data();
          final content =
          (data['content'] ?? '').toString().toLowerCase();
          final userName =
          (data['userName'] ?? '').toString().toLowerCase();
          final restaurantName =
          (data['restaurantName'] ?? '').toString().toLowerCase();
          return content.contains(_searchQuery) ||
              userName.contains(_searchQuery) ||
              restaurantName.contains(_searchQuery);
        }).toList();

        if (allPosts.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Chưa có bài viết nào.\nHãy là người đầu tiên chia sẻ món ngon nhé!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
          );
        }

        if (posts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.search_off_rounded,
                      size: 48, color: AppColors.textHint),
                  const SizedBox(height: 10),
                  Text(
                    'Không tìm thấy bài viết phù hợp với "$_searchQuery"',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          itemCount: posts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = posts[index];
            final data = doc.data();
            final userId = (data['userId'] ?? '').toString();
            final userName = (data['userName'] ?? 'Người dùng').toString();
            final content = (data['content'] ?? '').toString();
            final imageUrl = (data['imageUrl'] ?? '').toString();
            final restaurantName = (data['restaurantName'] ?? '').toString();
            final likeCount = (data['likeCount'] ?? 0) as num;
            final commentCount = (data['commentCount'] ?? 0) as num;
            final isMine = currentUid != null && currentUid == userId;

            return _PostCard(
              postId: doc.id,
              currentUid: currentUid,
              userName: userName,
              content: content,
              imageUrl: imageUrl,
              restaurantName: restaurantName,
              likeCount: likeCount.toInt(),
              commentCount: commentCount.toInt(),
              isMine: isMine,
              isAdmin: isAdmin,
              onEdit: () => _openEditPostSheet(
                postId: doc.id,
                oldContent: content,
                oldImageUrl: imageUrl,
              ),
              onDelete: () => _deletePost(doc.id),
              onLike: () => _toggleLike(doc.id),
              onCommentTap: () => _openCommentsSheet(doc.id, isAdmin),
            );
          },
        );
      },
      ),
    );
  }
}

class _PostEditorSheet extends StatefulWidget {
  final String title;
  final String submitLabel;
  final String initialContent;
  final String initialImageUrl;
  final Future<bool> Function(String content, String imageUrl, File? imageFile)
  onSubmit;

  const _PostEditorSheet({
    required this.title,
    required this.submitLabel,
    required this.onSubmit,
    this.initialContent = '',
    this.initialImageUrl = '',
  });

  @override
  State<_PostEditorSheet> createState() => _PostEditorSheetState();
}

class _PostEditorSheetState extends State<_PostEditorSheet> {
  late final TextEditingController _contentController;
  String _existingImageUrl = '';
  File? _pickedImage;
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(text: widget.initialContent);
    _existingImageUrl = widget.initialImageUrl;
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );

    if (picked == null) return;

    setState(() {
      _pickedImage = File(picked.path);
      _existingImageUrl = '';
    });
  }

  void _removeImage() {
    setState(() {
      _pickedImage = null;
      _existingImageUrl = '';
    });
  }

  Future<void> _submit() async {
    final content = _contentController.text.trim();
    final imageUrl = _existingImageUrl.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn chưa nhập nội dung bài viết')),
      );
      return;
    }

    setState(() => _isPosting = true);
    final success = await widget.onSubmit(content, imageUrl, _pickedImage);
    if (!mounted) return;
    setState(() => _isPosting = false);

    if (success) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = _existingImageUrl.trim();
    final pickedImage = _pickedImage;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                    _isPosting ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _contentController,
                autofocus: widget.initialContent.isEmpty,
                maxLines: 5,
                minLines: 4,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: 'Bạn đang nghĩ gì về món ngon hôm nay?',
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isPosting ? null : _pickImage,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  pickedImage == null && imageUrl.isEmpty
                      ? 'Chọn ảnh từ thiết bị'
                      : 'Đổi ảnh khác',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withOpacity(0.35)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
              if (pickedImage != null || imageUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: pickedImage != null
                          ? Image.file(
                        pickedImage,
                        width: double.infinity,
                        height: 170,
                        fit: BoxFit.cover,
                      )
                          : Image.network(
                        imageUrl,
                        width: double.infinity,
                        height: 170,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 90,
                          alignment: Alignment.center,
                          color: AppColors.background,
                          child: const Text('Không xem trước được ảnh'),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: InkWell(
                        onTap: _isPosting ? null : _removeImage,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _isPosting ? null : _submit,
                  icon: _isPosting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.send_rounded),
                  label:
                  Text(_isPosting ? 'Đang lưu...' : widget.submitLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final String postId;
  final String? currentUid;
  final String userName;
  final String content;
  final String imageUrl;
  final String restaurantName;
  final int likeCount;
  final int commentCount;
  final bool isMine;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onLike;
  final VoidCallback onCommentTap;

  const _PostCard({
    required this.postId,
    required this.currentUid,
    required this.userName,
    required this.content,
    required this.imageUrl,
    required this.restaurantName,
    required this.likeCount,
    required this.commentCount,
    required this.isMine,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
    required this.onLike,
    required this.onCommentTap,
  });

  @override
  Widget build(BuildContext context) {
    final canDelete = isMine || isAdmin;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withOpacity(0.12),
                child: const Icon(Icons.person, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  userName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (canDelete)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz_rounded),
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => [
                    if (isMine)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 20),
                            SizedBox(width: 8),
                            Text('Sửa bài'),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_outline,
                              size: 20, color: Colors.red),
                          const SizedBox(width: 8),
                          Text(
                            isMine ? 'Xóa bài' : 'Xóa bài (Admin)',
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (restaurantName.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '📍 $restaurantName',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            content,
            style: const TextStyle(fontSize: 15, height: 1.35),
          ),
          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imageUrl,
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 120,
                  alignment: Alignment.center,
                  color: AppColors.background,
                  child: const Text('Không tải được ảnh'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              _LikeButton(
                postId: postId,
                currentUid: currentUid,
                likeCount: likeCount,
                onTap: onLike,
              ),
              const SizedBox(width: 18),
              InkWell(
                onTap: onCommentTap,
                borderRadius: BorderRadius.circular(20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text('$commentCount'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final String postId;
  final bool isAdmin;
  final Future<bool> Function(String content) onAddComment;
  final Future<void> Function(String commentId) onDeleteComment;

  const _CommentsSheet({
    required this.postId,
    required this.isAdmin,
    required this.onAddComment,
    required this.onDeleteComment,
  });

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _commentController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isSending = true);
    final success = await widget.onAddComment(content);
    if (!mounted) return;
    setState(() => _isSending = false);

    if (success) {
      _commentController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _confirmDeleteComment(String commentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bình luận?'),
        content: const Text('Bạn chắc chắn muốn xóa bình luận này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await widget.onDeleteComment(commentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.72,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Bình luận',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: StreamBuilder(
                stream: FirebaseFirestore.instance
                    .collection('comments')
                    .where('postId', isEqualTo: widget.postId)
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child:
                    CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Không tải được bình luận.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }

                final comments = snapshot.data?.docs ?? [];
                if (comments.isEmpty) {
                  return const Center(
                    child: Text(
                      'Chưa có bình luận nào.\nHãy là người đầu tiên bình luận nhé!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }

                return ListView.separated(
                  reverse: false,
                  itemCount: comments.length,
                  separatorBuilder: (_, __) => const Divider(height: 18),
                  itemBuilder: (context, index) {
                    final doc = comments[index];
                    final data = doc.data();
                    final userId = (data['userId'] ?? '').toString();
                    final userName =
                    (data['userName'] ?? 'Người dùng').toString();
                    final content = (data['content'] ?? '').toString();
                    final isMine =
                        currentUid != null && currentUid == userId;
                    final canDelete = isMine || widget.isAdmin;

                    return InkWell(
                      onLongPress: canDelete
                          ? () => _confirmDeleteComment(doc.id)
                          : null,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor:
                              AppColors.primary.withOpacity(0.12),
                              child: const Icon(
                                Icons.person,
                                color: AppColors.primary,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          userName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (canDelete)
                                        InkWell(
                                          onTap: () =>
                                              _confirmDeleteComment(doc.id),
                                          borderRadius:
                                          BorderRadius.circular(18),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4),
                                            child: Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                              color: Colors.red,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    content,
                                    style: const TextStyle(height: 1.35),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: 'Nhập bình luận...',
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 46,
                  width: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _isSending ? null : _sendComment,
                    child: _isSending
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(Icons.send_rounded),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  final String postId;
  final String? currentUid;
  final int likeCount;
  final VoidCallback onTap;

  const _LikeButton({
    required this.postId,
    required this.currentUid,
    required this.likeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final uid = currentUid;

    if (uid == null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite_border,
                size: 20, color: AppColors.primary),
            const SizedBox(width: 4),
            Text('$likeCount'),
          ],
        ),
      );
    }

    final likeId = '${postId}_$uid';

    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('post_likes')
          .doc(likeId)
          .snapshots(),
      builder: (context, snapshot) {
      final isLiked = snapshot.data?.exists == true;

      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isLiked ? Icons.favorite : Icons.favorite_border,
              size: 20,
              color: AppColors.primary,
            ),
            const SizedBox(width: 4),
            Text(
              '$likeCount',
              style: TextStyle(
                color: isLiked ? AppColors.primary : null,
                fontWeight: isLiked ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    },
    );
  }
}