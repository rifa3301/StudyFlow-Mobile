import 'package:flutter/material.dart';

import 'api_service.dart';
import 'realtime_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';

class ResourceSocialSection extends StatefulWidget {
  final String token;
  final int resourceId;
  final RealtimeService realtimeService;

  const ResourceSocialSection({
    super.key,
    required this.token,
    required this.resourceId,
    required this.realtimeService,
  });

  @override
  State<ResourceSocialSection> createState() =>
      _ResourceSocialSectionState();
}

class _ResourceSocialSectionState
    extends State<ResourceSocialSection> {
  final TextEditingController _commentController =
  TextEditingController();

  List<Map<String, dynamic>> _comments = [];

  int _likes = 0;
  int _dislikes = 0;
  String? _userReaction;

  bool _isLoading = true;
  bool _isPosting = false;
  bool _isReacting = false;

  late final Function(dynamic) _commentListener;
  late final Function(dynamic) _reactionListener;

  @override
  void initState() {
    super.initState();

    _commentListener = _handleNewComment;
    _reactionListener = _handleReactionUpdate;

    widget.realtimeService.on(
      'new-comment',
      _commentListener,
    );

    widget.realtimeService.on(
      'reaction-updated',
      _reactionListener,
    );

    widget.realtimeService.emit(
      'join-resource',
      widget.resourceId,
    );

    _loadSocialData();
  }

  @override
  void dispose() {
    widget.realtimeService.off(
      'new-comment',
      _commentListener,
    );

    widget.realtimeService.off(
      'reaction-updated',
      _reactionListener,
    );

    widget.realtimeService.emit(
      'leave-resource',
      widget.resourceId,
    );

    _commentController.dispose();

    super.dispose();
  }

  Future<void> _loadSocialData() async {
    try {
      final results = await Future.wait([
        ApiService.getResourceComments(
          token: widget.token,
          resourceId: widget.resourceId,
        ),
        ApiService.getResourceReactions(
          token: widget.token,
          resourceId: widget.resourceId,
        ),
      ]);

      if (!mounted) return;

      final comments =
      results[0] as List<Map<String, dynamic>>;

      final reactionData =
      results[1] as Map<String, dynamic>;

      final reactions = Map<String, dynamic>.from(
        reactionData['reactions'] ?? {},
      );

      setState(() {
        _comments = comments;
        _likes = _toInt(reactions['likes']);
        _dislikes = _toInt(reactions['dislikes']);

        final reaction = reactions['user_reaction'];
        _userReaction = reaction?.toString();

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      debugPrint('Social data loading error: $error');
    }
  }

  int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  void _handleNewComment(dynamic payload) {
    if (payload is! Map) return;

    final comment = Map<String, dynamic>.from(payload);

    if (_toInt(comment['resource_id']) != widget.resourceId) {
      return;
    }

    final commentId = _toInt(comment['comment_id']);

    if (commentId <= 0) return;

    if (_comments.any(
          (item) => _toInt(item['comment_id']) == commentId,
    )) {
      return;
    }

    if (!mounted) return;

    setState(() {
      _comments.add(comment);
    });
  }

  void _handleReactionUpdate(dynamic payload) {
    if (payload is! Map) return;

    final update = Map<String, dynamic>.from(payload);

    if (_toInt(update['resourceId']) != widget.resourceId) {
      return;
    }

    if (!mounted) return;

    setState(() {
      _likes = _toInt(update['likes']);
      _dislikes = _toInt(update['dislikes']);
    });
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();

    if (text.isEmpty || _isPosting) return;

    setState(() {
      _isPosting = true;
    });

    try {
      final response = await ApiService.addResourceComment(
        token: widget.token,
        resourceId: widget.resourceId,
        commentText: text,
      );

      if (!mounted) return;

      final comment = Map<String, dynamic>.from(
        response['comment'] ?? {},
      );

      final commentId = _toInt(comment['comment_id']);

      if (commentId > 0 &&
          !_comments.any(
                (item) => _toInt(item['comment_id']) == commentId,
          )) {
        setState(() {
          _comments.add(comment);
        });
      }

      _commentController.clear();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPosting = false;
        });
      }
    }
  }

  Future<void> _submitReaction(String reaction) async {
    if (_isReacting) return;

    setState(() {
      _isReacting = true;
    });

    try {
      final response = await ApiService.reactToResource(
        token: widget.token,
        resourceId: widget.resourceId,
        reactionType: reaction,
      );

      if (!mounted) return;

      setState(() {
        _likes = _toInt(response['likes']);
        _dislikes = _toInt(response['dislikes']);
        _userReaction = reaction;
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isReacting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.thumb_up_alt_outlined,
              size: 17,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 6),
            const Text(
              'Reactions',
              style: AppTextStyles.body,
            ),
            const Spacer(),
            _reactionButton(
              icon: Icons.thumb_up_rounded,
              count: _likes,
              selected: _userReaction == 'like',
              onPressed: () => _submitReaction('like'),
            ),
            const SizedBox(width: 8),
            _reactionButton(
              icon: Icons.thumb_down_rounded,
              count: _dislikes,
              selected: _userReaction == 'dislike',
              onPressed: () => _submitReaction('dislike'),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 13),
          child: Divider(
            height: 1,
            color: AppColors.divider,
          ),
        ),
        Row(
          children: [
            const Icon(
              Icons.comment_outlined,
              size: 18,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 7),
            Text(
              'Comments (${_comments.length})',
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
          )
        else if (_comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No comments yet. Start the conversation!',
              style: AppTextStyles.caption,
            ),
          )
        else
          ..._comments.map(_buildComment),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                minLines: 1,
                maxLines: 3,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Write a comment...',
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(
                      color: AppColors.border,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(
                      color: AppColors.border,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _isPosting ? null : _postComment,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: _isPosting
                  ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _reactionButton({
    required IconData icon,
    required int count,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return TextButton.icon(
      onPressed: _isReacting ? null : onPressed,
      style: TextButton.styleFrom(
        foregroundColor: selected
            ? AppColors.primary
            : AppColors.textSecondary,
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 5,
        ),
        backgroundColor: selected
            ? AppColors.primaryLight
            : Colors.transparent,
      ),
      icon: Icon(icon, size: 17),
      label: Text('$count'),
    );
  }

  Widget _buildComment(Map<String, dynamic> comment) {
    final name = (
        comment['full_name'] ??
            comment['username'] ??
            'StudyFlow user'
    ).toString();

    final text = (comment['comment_text'] ?? '').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}