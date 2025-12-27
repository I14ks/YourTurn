import 'package:flutter/material.dart';
import 'package:yourturn/models/chat.dart';
import 'package:yourturn/screens/tab_chats/chat_screen.dart';
import 'package:yourturn/services/api_service.dart';

const Color primaryColor = Color(0xFFFF2969);
const Color borderColor = Color(0xFFEAEAEA);

class ChatsListScreen extends StatefulWidget {
  const ChatsListScreen({super.key});

  @override
  State<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends State<ChatsListScreen> {
  bool _isLoading = true;
  String? _error;
  List<ChatSummary> _chats = [];
  // Храним информацию о прочитанных чатах (chatId -> unreadCount на момент прочтения)
  // Если чат был прочитан, сохраняем счетчик на момент прочтения
  // При следующей загрузке, если счетчик не увеличился, показываем 0
  final Map<String, int> _readChatsUnreadCount = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading) {
      setState(() { _isLoading = true; _error = null; });
    }
    try {
      final chats = await ApiService.getChats();
      setState(() {
        // Обновляем список чатов
        // Для прочитанных чатов сохраняем счетчик 0, если новых сообщений не было
        _chats = chats.map((chat) {
          // Проверяем, есть ли последнее сообщение в кеше, которое новее, чем с сервера
          final cachedLastMessage = ChatScreen.getLastMessage(chat.chatId);
          String lastMessageText = chat.lastMessageText;
          DateTime lastMessageAt = chat.lastMessageAt;
          
          // Если есть сообщение в кеше и оно новее, чем с сервера, используем его
          if (cachedLastMessage != null) {
            if (cachedLastMessage.createdAt.isAfter(chat.lastMessageAt)) {
              lastMessageText = cachedLastMessage.text;
              lastMessageAt = cachedLastMessage.createdAt;
            }
          }
          
          // Если чат был прочитан (есть в _readChatsUnreadCount)
          if (_readChatsUnreadCount.containsKey(chat.chatId)) {
            final savedUnreadCount = _readChatsUnreadCount[chat.chatId]!;
            // Если текущий счетчик меньше или равен сохраненному, значит новых сообщений не было
            // Сохраняем счетчик 0
            if (chat.unreadCount <= savedUnreadCount) {
              return chat.copyWith(
                unreadCount: 0,
                lastMessageText: lastMessageText,
                lastMessageAt: lastMessageAt,
              );
            }
            // Если счетчик увеличился, значит пришли новые сообщения
            // Показываем разницу (новые непрочитанные) и обновляем сохраненное значение
            final newUnreadCount = chat.unreadCount - savedUnreadCount;
            _readChatsUnreadCount[chat.chatId] = chat.unreadCount;
            return chat.copyWith(
              unreadCount: newUnreadCount,
              lastMessageText: lastMessageText,
              lastMessageAt: lastMessageAt,
            );
          }
          // Если чат не был прочитан, показываем счетчик как есть с сервера, но используем последнее сообщение из кеша, если оно новее
          return chat.copyWith(
            lastMessageText: lastMessageText,
            lastMessageAt: lastMessageAt,
          );
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: primaryColor));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _load, child: const Text('Повторить')),
          ],
        ),
      );
    }
    if (_chats.isEmpty) {
      return const Center(child: Text('Пока нет чатов'));
    }

    return ListView.separated(
      itemCount: _chats.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: borderColor),
      itemBuilder: (context, index) {
        final chat = _chats[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: primaryColor.withOpacity(0.15),
            child: Text(chat.userName.isNotEmpty ? chat.userName[0] : '?', style: const TextStyle(color: primaryColor)),
          ),
          title: Text(chat.userName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(chat.lastMessageText, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: chat.unreadCount > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(12)),
                  child: Text('${chat.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                )
              : null,
          onTap: () async {
            final openedChatId = chat.chatId;
            
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  chatId: openedChatId,
                  title: chat.userName,
                  userId: chat.userId,
                  userName: chat.userName,
                ),
              ),
            );
            
            // Получаем последнее сообщение из кеша ChatScreen
            final lastMessage = ChatScreen.getLastMessage(openedChatId);
            
            // Помечаем чат как прочитанный - сохраняем текущий счетчик с сервера
            // Загружаем актуальные данные с сервера после того, как чат был помечен как прочитанный
            try {
              final updatedChats = await ApiService.getChats();
              final updatedChat = updatedChats.firstWhere(
                (c) => c.chatId == openedChatId,
                orElse: () => chat,
              );
              // Сохраняем актуальный счетчик с сервера на момент прочтения
              // После markChatAsRead в ChatScreen счетчик должен быть 0 или меньше
              _readChatsUnreadCount[openedChatId] = updatedChat.unreadCount;
              
              // Обновляем список чатов с последним сообщением из кеша
              setState(() {
                _chats = _chats.map((c) {
                  if (c.chatId == openedChatId) {
                    // Если есть последнее сообщение в кеше, используем его
                    if (lastMessage != null) {
                      return c.copyWith(
                        unreadCount: 0,
                        lastMessageText: lastMessage.text,
                        lastMessageAt: lastMessage.createdAt,
                      );
                    }
                    // Иначе используем данные с сервера
                    return c.copyWith(
                      unreadCount: 0,
                      lastMessageText: updatedChat.lastMessageText,
                      lastMessageAt: updatedChat.lastMessageAt,
                    );
                  }
                  return c;
                }).toList();
              });
            } catch (e) {
              // Если не удалось загрузить, используем текущий счетчик (который уже должен быть 0)
              _readChatsUnreadCount[openedChatId] = 0;
              
              // Обновляем список чатов с последним сообщением из кеша
              if (lastMessage != null) {
                setState(() {
                  _chats = _chats.map((c) {
                    if (c.chatId == openedChatId) {
                      return c.copyWith(
                        unreadCount: 0,
                        lastMessageText: lastMessage.text,
                        lastMessageAt: lastMessage.createdAt,
                      );
                    }
                    return c;
                  }).toList();
                });
              } else {
                // Если нет последнего сообщения в кеше, просто обновляем счетчик
                setState(() {
                  _chats = _chats.map((c) {
                    if (c.chatId == openedChatId) {
                      return c.copyWith(unreadCount: 0);
                    }
                    return c;
                  }).toList();
                });
              }
            }
            
            // Обновляем список чатов после возврата, чтобы получить актуальные данные
            // Но счетчик для прочитанного чата останется 0, если новых сообщений не было
            // Загружаем без показа индикатора загрузки
            _load(showLoading: false);
          },
        );
      },
    );
  }
}


