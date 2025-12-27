class ChatSummary {
  final String chatId;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final String lastMessageText;
  final DateTime lastMessageAt;
  final int unreadCount;

  ChatSummary({
    required this.chatId,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  factory ChatSummary.fromJson(Map<String, dynamic> json) {
    return ChatSummary(
      chatId: json['chatId'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      userAvatarUrl: json['userAvatarUrl'] as String?,
      lastMessageText: json['lastMessageText'] as String? ?? '',
      lastMessageAt: DateTime.tryParse(json['lastMessageAt'] as String? ?? '') ?? DateTime.now(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  ChatSummary copyWith({
    String? chatId,
    String? userId,
    String? userName,
    String? userAvatarUrl,
    String? lastMessageText,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ChatSummary(
      chatId: chatId ?? this.chatId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatarUrl: userAvatarUrl ?? this.userAvatarUrl,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}


