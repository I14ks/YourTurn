import 'package:flutter/material.dart';
import 'package:yourturn/models/message.dart';
import 'package:yourturn/services/api_service.dart';
import 'package:yourturn/screens/user_profile_view_screen.dart';

const Color primaryColor = Color(0xFFFF2969);
const Color secondaryColor = Color(0xFFFFAC3D);
const Color borderColor = Color(0xFFEAEAEA);
const Color gray900 = Color(0xFF1F2937);

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String title;
  final String userId;
  final String userName;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.title,
    required this.userId,
    required this.userName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
  
  // Статический кеш сообщений для всех экземпляров ChatScreen
  static final Map<String, List<Message>> _messagesCache = {};
  
  // Статический метод для получения последнего сообщения из кеша
  static Message? getLastMessage(String chatId) {
    final messages = _messagesCache[chatId];
    if (messages == null || messages.isEmpty) return null;
    return messages.last;
  }
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  bool _isLoading = true;
  String? _error;
  List<Message> _messages = [];
  Message? _replyTarget;
  final Map<int, double> _dragDistances = {};
  final Map<int, AnimationController> _animationControllers = {};

  @override
  void initState() {
    super.initState();
    // Проверяем кеш перед загрузкой
    final cachedMessages = ChatScreen._messagesCache[widget.chatId];
    if (cachedMessages != null && cachedMessages.isNotEmpty) {
      // Если есть кешированные сообщения, показываем их сразу без индикатора загрузки
      // ВАЖНО: создаем копию списка, чтобы избежать проблем с мутациями
      setState(() {
        _messages = List<Message>.from(cachedMessages);
        _isLoading = false;
      });
      // Загружаем обновления в фоне без скролла
      _load(showLoading: false, shouldScroll: false);
    } else {
      // Если кеша нет, загружаем без показа индикатора загрузки
      // Показываем пустой список, пока загружаются данные
      setState(() {
        _messages = [];
        _isLoading = false;
      });
      // При первой загрузке тоже не скроллим, чтобы избежать дёргания
      _load(showLoading: false, shouldScroll: false);
    }
  }

  Future<void> _load({bool showLoading = true, bool shouldScroll = true}) async {
    if (showLoading) {
      setState(() { _isLoading = true; _error = null; });
    }
    try {
      final msgs = await ApiService.getMessages(widget.chatId);
      // Помечаем сообщения как прочитанные после загрузки
      await ApiService.markChatAsRead(widget.chatId);
      
      // Обновляем состояние сообщений - помечаем все как прочитанные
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
      final oldCachedMessages = ChatScreen._messagesCache[widget.chatId] ?? [];
      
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
      ChatScreen._messagesCache[widget.chatId] = List<Message>.from(allMessages);
      
      // Объединяем все обновления в один setState для предотвращения дёргания
      setState(() {
        _messages = allMessages;
        _isLoading = false;
      });
      
      // Скроллим только если явно запрошено (например, при отправке нового сообщения)
      if (shouldScroll) {
        _scrollToEnd();
      }
    } catch (e) {
      setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    final sent = await ApiService.sendMessage(
      widget.chatId,
      text,
      replyToMessageId: _replyTarget?.id,
      replyToText: _replyTarget?.text,
    );
    setState(() {
      _messages.add(sent);
      _replyTarget = null;
    });
    // Обновляем кеш с новым сообщением
    // ВАЖНО: создаем новый список, чтобы гарантировать обновление кеша
    ChatScreen._messagesCache[widget.chatId] = List<Message>.from(_messages);
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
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
    _controller.dispose();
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
    final isMobile = MediaQuery.of(context).size.width < 600;
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        actions: isMobile
            ? [
                IconButton(
                  icon: const Icon(Icons.person, color: primaryColor),
                  onPressed: () {
                    showUserProfileDialog(
                      context,
                      userId: widget.userId,
                      userName: widget.userName,
                    );
                  },
                  tooltip: 'Профиль',
                ),
              ]
            : null,
      ),
      body: Container(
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
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator(color: primaryColor)))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 8),
                      ElevatedButton(onPressed: _load, child: const Text('Повторить')),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  itemCount: _messages.length,
                  cacheExtent: 500,
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: true,
                  itemBuilder: (context, index) {
                    final m = _messages[index];
                    final isMine = m.senderId == 'me';
                    final GlobalKey messageKey = GlobalKey();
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
                    
                    // Используем key для каждого элемента, чтобы Flutter мог правильно отслеживать изменения
                    return GestureDetector(
                      key: ValueKey(m.id),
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
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Align(
                          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Transform.translate(
                            offset: Offset(isMobile ? (currentDragDistance) : 0.0, 0.0),
                            child: GestureDetector(
                        onLongPress: () async {
                          final RenderBox? renderBox = messageKey.currentContext?.findRenderObject() as RenderBox?;
                          final Offset? position = renderBox?.localToGlobal(Offset.zero);
                          final Size? size = renderBox?.size;
                          
                          final screenSize = MediaQuery.of(context).size;
                          final menuX = position != null && size != null 
                              ? (isMine ? position.dx : position.dx + size.width)
                              : screenSize.width / 2;
                          final menuY = position != null && size != null
                              ? position.dy + size.height / 2
                              : screenSize.height / 2;
                          
                          final selected = await showMenu<String>(
                            context: context,
                            position: RelativeRect.fromLTRB(
                              menuX,
                              menuY,
                              screenSize.width - menuX,
                              screenSize.height - menuY,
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
                            setState(() {
                              _replyTarget = m;
                            });
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _inputFocusNode.requestFocus();
                            });
                          }
                        },
                        child: Container(
                          key: messageKey,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: isMine ? primaryColor : Colors.grey.shade200,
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
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_fmtTime(m.createdAt), style: TextStyle(fontSize: 11, color: isMine ? Colors.white70 : Colors.black54)),
                                  if (isMine) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      m.isRead ? Icons.done_all : Icons.done,
                                      size: 14,
                                      color: m.isRead ? Colors.lightBlueAccent : Colors.white70,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            SafeArea(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: borderColor, width: 1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyTarget != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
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
                              onTap: () {
                                setState(() {
                                  _replyTarget = null;
                                });
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                child: const Icon(Icons.close, size: 16, color: Colors.black45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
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
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _send,
                          icon: const Icon(Icons.send, color: primaryColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}


