import 'package:flutter/material.dart';
import 'package:yourturn/models/chat.dart';
import 'package:yourturn/models/message.dart';
import 'package:yourturn/services/api_service.dart';
import 'package:yourturn/utils/web_context_menu.dart';
import 'package:flutter/services.dart';
import 'package:yourturn/screens/user_profile_view_screen.dart';
import 'package:yourturn/screens/tab_chats/chat_screen.dart';

// Стилистика, согласованная с остальными экранами
const Color primaryColor = Color(0xFFFF2969);
const Color secondaryColor = Color(0xFFFFAC3D);
const Color borderColor = Color(0xFFEAEAEA);
const Color gray900 = Color(0xFF1F2937);

class ChatsSplitScreen extends StatefulWidget {
  const ChatsSplitScreen({super.key});

  @override
  State<ChatsSplitScreen> createState() => _ChatsSplitScreenState();
}

class _ChatsSplitScreenState extends State<ChatsSplitScreen> with TickerProviderStateMixin {
  bool _loadingChats = true;
  String? _chatsError;
  List<ChatSummary> _chats = [];
  // Храним информацию о прочитанных чатах (chatId -> unreadCount на момент прочтения)
  // Если чат был прочитан, сохраняем счетчик на момент прочтения
  // При следующей загрузке, если счетчик не увеличился, показываем 0
  final Map<String, int> _readChatsUnreadCount = {};

  String? _selectedChatId;
  String? _selectedTitle;

  bool _loadingMessages = false;
  String? _messagesError;
  final Map<String, List<Message>> _messagesByChatId = {};
  final TextEditingController _inputController = TextEditingController();
  
  // Геттер для получения сообщений текущего чата
  List<Message> get _messages {
    if (_selectedChatId == null) return [];
    return _messagesByChatId[_selectedChatId!] ?? [];
  }
  final ScrollController _scrollController = ScrollController();
  Message? _replyTarget;
  final FocusNode _inputFocusNode = FocusNode();
  final Map<int, double> _dragDistances = {};
  final Map<int, AnimationController> _animationControllers = {};

  @override
  void initState() {
    super.initState();
    _loadChats();
    // Блокируем нативное контекстное меню браузера на время экрана чатов
    enableContextMenuBlock();
  }

  Future<void> _loadChats({bool showLoading = true}) async {
    if (showLoading) {
      setState(() { _loadingChats = true; _chatsError = null; });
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
        _loadingChats = false;
      });
      // Не выбираем чат автоматически - пользователь должен сам выбрать чат
      // Это работает и для десктопа, и для мобильных устройств
    } catch (e) {
      setState(() { _chatsError = e.toString(); _loadingChats = false; });
    }
  }

  Future<void> _selectChat(String chatId, String title) async {
    setState(() {
      _selectedChatId = chatId;
      _selectedTitle = title;
      _messagesError = null;
    });
    
    // Показываем индикатор загрузки только если сообщений нет в кеше
    final hasCachedMessages = _messagesByChatId.containsKey(chatId) && _messagesByChatId[chatId]!.isNotEmpty;
    if (!hasCachedMessages) {
      setState(() {
        _loadingMessages = true;
      });
    }
    
    try {
      // Загружаем сообщения с сервера для текущего чата
      final msgs = await ApiService.getMessages(chatId);
      // Помечаем сообщения как прочитанные после загрузки
      await ApiService.markChatAsRead(chatId);
      
      // Обновляем сообщения - помечаем все свои как прочитанные
      final updatedMsgs = msgs.map((msg) {
        if (msg.senderId == 'me') {
          return Message(
            id: msg.id,
            chatId: msg.chatId,
            senderId: msg.senderId,
            text: msg.text,
            createdAt: msg.createdAt,
            replyToMessageId: msg.replyToMessageId,
            replyToText: msg.replyToText,
            isRead: true,
          );
        }
        return msg;
      }).toList();
      
      // ВАЖНО: Сообщения с сервера - это источник истины
      // Полностью заменяем все сообщения собеседника на те, что пришли с сервера
      // Сохраняем только наши отправленные сообщения, которых еще нет на сервере
      
      final serverMessageIds = updatedMsgs.map((m) => m.id).toSet();
      
      // Берем только наши отправленные сообщения из кеша для ЭТОГО chatId
      // ВАЖНО: берем из кеша ДО обновления, чтобы найти pending сообщения
      final oldCachedMessages = _messagesByChatId[chatId] ?? [];
      
      // Фильтруем только наши сообщения, которых еще нет на сервере
      // Это сообщения, которые мы отправили, но сервер их еще не вернул
      final pendingMessages = oldCachedMessages.where((msg) => 
        msg.senderId == 'me' && !serverMessageIds.contains(msg.id)
      ).toList();
      
      // КРИТИЧЕСКИ ВАЖНО: Начинаем с ВСЕХ сообщений с сервера
      // Это полностью заменяет ВСЕ сообщения собеседника
      // Сообщения с сервера имеют приоритет над любыми старыми сообщениями в кеше
      final allMessages = <Message>[...updatedMsgs];
      
      // Добавляем только наши pending сообщения, которых еще нет на сервере
      // Эти сообщения мы отправили, но они еще не синхронизировались
      allMessages.addAll(pendingMessages);
      
      // Сортируем по времени
      allMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      
      // Всегда обновляем кеш и UI
      // ВАЖНО: полностью заменяем кеш для этого chatId, чтобы сообщения собеседника обновились
      
      // Помечаем чат как прочитанный - сохраняем текущий счетчик с сервера
      // Загружаем актуальные данные с сервера после того, как чат был помечен как прочитанный
      try {
        final updatedChats = await ApiService.getChats();
        final updatedChat = updatedChats.firstWhere(
          (c) => c.chatId == chatId,
          orElse: () => _chats.firstWhere((c) => c.chatId == chatId, orElse: () => _chats.first),
        );
        // Сохраняем актуальный счетчик с сервера на момент прочтения
        // После markChatAsRead счетчик должен быть 0 или меньше
        _readChatsUnreadCount[chatId] = updatedChat.unreadCount;
      } catch (e) {
        // Если не удалось загрузить, используем текущий счетчик (который уже должен быть 0)
        _readChatsUnreadCount[chatId] = 0;
      }
      
      setState(() {
        // КРИТИЧЕСКИ ВАЖНО: Полностью заменяем кеш для этого chatId
        // Создаем новый список, чтобы гарантировать обновление
        _messagesByChatId[chatId] = List<Message>.from(allMessages);
        _loadingMessages = false;
        
        // Обновляем последнее сообщение в списке чатов
        final lastMessage = allMessages.isNotEmpty ? allMessages.last : null;
        final lastMessageText = lastMessage?.text ?? '';
        final lastMessageAt = lastMessage?.createdAt ?? DateTime.now();
        
        // Обновляем счетчик непрочитанных и последнее сообщение для текущего чата
        _chats = _chats.map((chat) {
          if (chat.chatId == chatId) {
            return chat.copyWith(
              unreadCount: 0,
              lastMessageText: lastMessageText,
              lastMessageAt: lastMessageAt,
            );
          }
          return chat;
        }).toList();
      });
      // Не скроллим вниз при переключении, сохраняем позицию
      // _scrollToEnd() вызывается только при отправке нового сообщения
    } catch (e) {
      setState(() { _messagesError = e.toString(); _loadingMessages = false; });
    }
  }

  Future<void> _sendMessage() async {
    if (_selectedChatId == null) return;
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    final sent = await ApiService.sendMessage(
      _selectedChatId!,
      text,
      replyToMessageId: _replyTarget?.id,
      replyToText: _replyTarget?.text,
    );
    setState(() {
      // Добавляем сообщение в кеш
      if (!_messagesByChatId.containsKey(_selectedChatId!)) {
        _messagesByChatId[_selectedChatId!] = [];
      }
      _messagesByChatId[_selectedChatId!]!.add(sent);
      _replyTarget = null;
      
      // Обновляем последнее сообщение в списке чатов
      _chats = _chats.map((chat) {
        if (chat.chatId == _selectedChatId) {
          return chat.copyWith(
            lastMessageText: sent.text,
            lastMessageAt: sent.createdAt,
          );
        }
        return chat;
      }).toList();
    });
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent + 80);
      }
    });
  }

  void _scrollToMessage(String messageId) {
    final messageIndex = _messages.indexWhere((msg) => msg.id == messageId);
    if (messageIndex == -1) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        // Примерная высота одного сообщения
        final itemHeight = 80.0;
        final targetOffset = messageIndex * itemHeight;
        
        _scrollController.animateTo(
          targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    disableContextMenuBlock();
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    for (var controller in _animationControllers.values) {
      controller.dispose();
    }
    _animationControllers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 800;

        if (!isWide) {
          // На узких экранах показываем просто список с навигацией на отдельный экран
          return _buildLeftPanel(fullscreen: true, isMobile: true);
        }

        return Row(
          children: [
            SizedBox(
              width: 320,
              child: _buildLeftPanel(fullscreen: false, isMobile: false),
            ),
            Container(width: 1, color: borderColor),
            Expanded(child: _buildRightPanel()),
          ],
        );
      },
    );
  }

  Widget _buildLeftPanel({required bool fullscreen, required bool isMobile}) {
    final content = _loadingChats
        ? const Center(child: CircularProgressIndicator(color: primaryColor))
        : _chatsError != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_chatsError!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 8),
                    ElevatedButton(onPressed: _loadChats, child: const Text('Повторить')),
                  ],
                ),
              )
            : _chats.isEmpty
                ? const Center(child: Text('Пока нет чатов'))
                : ListView.separated(
                    itemCount: _chats.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: borderColor),
                    itemBuilder: (context, index) {
                      final chat = _chats[index];
                      final selected = chat.chatId == _selectedChatId;
                      return Material(
                        color: selected ? primaryColor.withOpacity(0.06) : Colors.white,
                        child: ListTile(
                          leading: GestureDetector(
                            onTap: () {
                              showUserProfileDialog(context, userId: chat.userId, userName: chat.userName);
                            },
                            child: CircleAvatar(
                              backgroundColor: primaryColor.withOpacity(0.15),
                              child: Text(
                                chat.userName.isNotEmpty ? chat.userName[0] : '?',
                                style: const TextStyle(color: primaryColor),
                              ),
                            ),
                          ),
                          title: Text(
                            chat.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: gray900),
                          ),
                          subtitle: Text(
                            chat.lastMessageText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: gray900),
                          ),
                          trailing: chat.unreadCount > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(12)),
                                  child: Text('${chat.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                                )
                              : null,
                          onTap: () async {
                            if (isMobile) {
                              // На мобильных устройствах переходим на отдельный экран чата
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
                              _loadChats(showLoading: false);
                            } else {
                              // На десктопе выбираем чат в split-view
                              if (_selectedChatId != chat.chatId) {
                                _selectChat(chat.chatId, chat.userName);
                              }
                            }
                          },
                        ),
                      );
                    },
                  );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: borderColor, width: 1)),
            ),
            child: Row(
              children: const [
                Icon(Icons.chat_bubble, color: primaryColor),
                SizedBox(width: 8),
                Text('Чаты', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _buildRightPanel() {
      if (_selectedChatId == null) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primaryColor.withOpacity(0.12),
                secondaryColor.withOpacity(0.12),
              ],
            ),
          ),
          child: const Center(
            child: Text('Выберите чат слева', style: TextStyle(color: Colors.black54)),
          ),
        );
      }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primaryColor.withOpacity(0.12),
            secondaryColor.withOpacity(0.12),
          ],
        ),
      ),
      child: Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: borderColor, width: 1)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: () {
                      if (_selectedChatId != null) {
                        final chat = _chats.firstWhere(
                          (c) => c.chatId == _selectedChatId,
                          orElse: () => _chats.first,
                        );
                        showUserProfileDialog(context, userId: chat.userId, userName: chat.userName);
                      }
                    },
                    child: const Icon(Icons.person, color: primaryColor),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _selectedTitle ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: gray900),
                  ),
                ],
              ),
            ],
          ),
        ),

        Expanded(
          child: Container(
            color: Colors.transparent,
            child: _loadingMessages
                ? const Center(child: CircularProgressIndicator(color: primaryColor))
                : _messagesError != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_messagesError!, style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 8),
                            ElevatedButton(onPressed: () { if (_selectedChatId != null && _selectedTitle != null) { _selectChat(_selectedChatId!, _selectedTitle!); } }, child: const Text('Повторить')),
                          ],
                        ),
                      )
                    : ListView.builder(
                        key: ValueKey(_selectedChatId), // Принудительно обновляем при смене чата
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final m = _messages[index];
                          final isMine = m.senderId == 'me';
                          final isMobile = MediaQuery.of(context).size.width < 600;
                          
                          // Инициализируем AnimationController для этого сообщения, если его еще нет
                          if (isMobile && !_animationControllers.containsKey(index)) {
                            _animationControllers[index] = AnimationController(
                              vsync: this,
                              duration: const Duration(milliseconds: 300),
                            );
                          }
                          
                          final animationController = _animationControllers[index];
                          final currentDragDistance = _dragDistances[index] ?? 0.0;
                          
                          return Align(
                            alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onHorizontalDragStart: (details) {
                                if (isMobile) {
                                  _dragDistances[index] = 0.0;
                                  if (animationController != null) {
                                    animationController.stop();
                                    animationController.reset();
                                  }
                                }
                              },
                              onHorizontalDragUpdate: (details) {
                                if (isMobile) {
                                  final delta = details.primaryDelta ?? 0.0;
                                  // Разрешаем только свайп влево (отрицательные значения)
                                  final newDistance = (currentDragDistance + delta).clamp(-200.0, 0.0);
                                  setState(() {
                                    _dragDistances[index] = newDistance;
                                  });
                                }
                              },
                              onHorizontalDragEnd: (details) {
                                if (isMobile) {
                                  final dragDistance = _dragDistances[index] ?? 0.0;
                                  final hasEnoughDistance = dragDistance < -50;
                                  final hasEnoughVelocity = details.primaryVelocity != null && details.primaryVelocity! < -150;
                                  
                                  if (hasEnoughDistance || hasEnoughVelocity) {
                                    // Свайп влево - устанавливаем цель ответа
                                    setState(() {
                                      _replyTarget = m;
                                    });
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      _inputFocusNode.requestFocus();
                                    });
                                  }
                                  
                                  // Анимируем возврат на место
                                  if (animationController != null) {
                                    final returnAnimation = Tween<double>(
                                      begin: dragDistance,
                                      end: 0.0,
                                    ).animate(CurvedAnimation(
                                      parent: animationController,
                                      curve: Curves.easeOut,
                                    ));
                                    
                                    returnAnimation.addListener(() {
                                      setState(() {
                                        _dragDistances[index] = returnAnimation.value;
                                      });
                                    });
                                    
                                    animationController.forward().then((_) {
                                      setState(() {
                                        _dragDistances.remove(index);
                                      });
                                    });
                                  } else {
                                    _dragDistances.remove(index);
                                  }
                                }
                              },
                              child: Transform.translate(
                                offset: Offset(isMobile ? (currentDragDistance) : 0.0, 0.0),
                                child: GestureDetector(
                              onLongPress: () {
                                setState(() { _replyTarget = m; });
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  _inputFocusNode.requestFocus();
                                });
                              },
                              onSecondaryTapDown: (details) async {
                                final selected = await showMenu<String>(
                                  context: context,
                                  position: RelativeRect.fromLTRB(
                                    details.globalPosition.dx,
                                    details.globalPosition.dy,
                                    details.globalPosition.dx,
                                    details.globalPosition.dy,
                                  ),
                                  color: Colors.transparent,
                                  elevation: 0,
                                  shape: const RoundedRectangleBorder(
                                    side: BorderSide(color: Colors.transparent, width: 0),
                                    borderRadius: BorderRadius.all(Radius.circular(8)),
                                  ),
                                  items: [
                                    PopupMenuItem<String>(
                                      value: 'reply',
                                      padding: EdgeInsets.zero,
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [primaryColor, secondaryColor],
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                          ),
                                          borderRadius: BorderRadius.all(Radius.circular(8)),
                                        ),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(Icons.reply, color: Colors.white, size: 18),
                                            SizedBox(width: 8),
                                            Text(
                                              'Ответить',
                                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                                if (selected == 'reply') {
                                  setState(() { _replyTarget = m; });
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    _inputFocusNode.requestFocus();
                                  });
                                }
                              },
                              child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.5),
                              decoration: BoxDecoration(
                                color: isMine ? primaryColor : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (m.replyToText != null && m.replyToText!.isNotEmpty && m.replyToMessageId != null)
                                    InkWell(
                                      onTap: () {
                                        _scrollToMessage(m.replyToMessageId!);
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        margin: const EdgeInsets.only(bottom: 6),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isMine ? Colors.white.withOpacity(0.15) : Colors.black.withOpacity(0.05),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.reply,
                                              size: 14,
                                              color: isMine ? Colors.white70 : Colors.black54,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                m.replyToText!,
                                                style: TextStyle(
                                                  color: isMine ? Colors.white70 : Colors.black54,
                                                  fontStyle: FontStyle.italic,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  Text(
                                    m.text,
                                    style: TextStyle(color: isMine ? Colors.white : Colors.black87),
                                  ),
                                  if (isMine) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _fmtTime(m.createdAt),
                                          style: TextStyle(fontSize: 11, color: Colors.white70),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          m.isRead ? Icons.done_all : Icons.done,
                                          size: 14,
                                          color: m.isRead ? Colors.lightBlueAccent : Colors.white70,
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ),

        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: borderColor, width: 1)),
            ),
            child: Row(
              children: [
                if (_replyTarget != null)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        border: Border.all(color: borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.reply, size: 16, color: primaryColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _replyTarget!.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: gray900, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () { setState(() { _replyTarget = null; }); },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              child: const Icon(Icons.close, size: 16, color: Colors.black45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: Shortcuts(
                    shortcuts: <ShortcutActivator, Intent>{
                      const SingleActivator(LogicalKeyboardKey.enter): const _SendMessageIntent(),
                    },
                    child: Actions(
                      actions: <Type, Action<Intent>>{
                        _SendMessageIntent: CallbackAction<_SendMessageIntent>(
                          onInvoke: (intent) {
                            _sendMessage();
                            return null;
                          },
                        ),
                      },
                      child: TextField(
                        controller: _inputController,
                        focusNode: _inputFocusNode,
                        style: const TextStyle(color: gray900, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Сообщение...',
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: primaryColor.withOpacity(0.4), width: 1),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: primaryColor.withOpacity(0.4), width: 1),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: primaryColor, width: 2),
                          ),
                        ),
                        minLines: 1,
                        maxLines: 4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _sendMessage,
                  icon: const Icon(Icons.send, color: primaryColor),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
    );
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _SendMessageIntent extends Intent {
  const _SendMessageIntent();
}


