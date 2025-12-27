import 'package:flutter/material.dart';

const Color primaryColor = Color(0xFFFF2969);
const Color secondaryColor = Color(0xFFFFAC3D);
const Color borderColor = Color(0xFFEAEAEA);
const Color gray900 = Color(0xFF1F2937);
const Color gray600 = Color(0xFF4B5563);

class UserProfileViewScreen extends StatefulWidget {
  final String userId;
  final String userName;

  const UserProfileViewScreen({super.key, required this.userId, required this.userName});

  @override
  State<UserProfileViewScreen> createState() => _UserProfileViewScreenState();
}

class _UserProfileViewScreenState extends State<UserProfileViewScreen> {
  bool _loading = true;
  String? _error;

  late _ProfileData _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    await Future.delayed(const Duration(milliseconds: 250));
    // MOCK: заполняем данные профиля
    _data = _ProfileData(
      firstName: widget.userName.split(' ').first,
      lastName: widget.userName.contains(' ') ? widget.userName.split(' ').sublist(1).join(' ') : '',
      description: 'Люблю путешествия, кофе и долгие прогулки. Открыт к знакомствам и интересным беседам.',
      age: 27,
      city: 'Москва',
      photos: [
        'https://images.unsplash.com/photo-1544005313-94ddf0286df2?q=80&w=1200&auto=format&fit=crop',
        'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?q=80&w=1200&auto=format&fit=crop',
        'https://images.unsplash.com/photo-1517841905240-472988babdf9?q=80&w=1200&auto=format&fit=crop',
      ],
      smokes: false,
      drinks: true,
    );
    if (!mounted) return;
    setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: borderColor, width: 1)),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: gray900),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [primaryColor, secondaryColor],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        widget.userName.isNotEmpty ? widget.userName[0] : '?',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: gray900),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    primaryColor.withOpacity(0.06),
                    secondaryColor.withOpacity(0.06),
                  ],
                ),
              ),
              child: Center(
                child: _buildBody(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const SizedBox(
        width: 520,
        child: Center(child: CircularProgressIndicator(color: primaryColor)),
      );
    }
    if (_error != null) {
      return SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Повторить')),
          ],
        ),
      );
    }

    return Container(
      width: 900,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Левая колонка: аватар + основное
          SizedBox(
            width: 280,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [primaryColor, secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.25),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      ("${_data.firstName} ${_data.lastName}").trim().isNotEmpty ? ("${_data.firstName} ${_data.lastName}")[0] : '?',
                      style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "${_data.firstName} ${_data.lastName}".trim(),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: gray900),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.cake, size: 18, color: gray600),
                    const SizedBox(width: 6),
                    Text('${_data.age} лет', style: const TextStyle(color: gray600)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 18, color: gray600),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_data.city, style: const TextStyle(color: gray600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('О себе', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                const SizedBox(height: 8),
                Text(_data.description, style: const TextStyle(color: gray600, height: 1.4)),
                const SizedBox(height: 24),
                const Text('Жизненная позиция', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                const SizedBox(height: 12),
                _buildStanceRow('Курит', _data.smokes),
                const SizedBox(height: 8),
                _buildStanceRow('Пьёт', _data.drinks),
              ],
            ),
          ),
          const SizedBox(width: 24),
          // Правая колонка: фото
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Фотографии', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                const SizedBox(height: 12),
                _buildPhotosGrid(_data.photos),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosGrid(List<String> urls) {
    if (urls.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: const Text('Нет фотографий', style: TextStyle(color: gray600)),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 700 ? 3 : 2;
        final spacing = 12.0;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 1.2,
          ),
          itemCount: urls.length,
          itemBuilder: (context, index) {
            final url = urls[index];
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Ink.image(
                  image: NetworkImage(url),
                  fit: BoxFit.cover,
                  child: InkWell(
                    onTap: () {},
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStanceRow(String label, bool value) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label, style: const TextStyle(color: gray600)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (value ? primaryColor : Colors.grey).withOpacity(0.1),
            border: Border.all(color: (value ? primaryColor : Colors.grey).withOpacity(0.4)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(value ? 'Да' : 'Нет', style: TextStyle(color: value ? primaryColor : Colors.grey.shade700, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _ProfileData {
  final String firstName;
  final String lastName;
  final String description;
  final int age;
  final String city;
  final List<String> photos;
  final bool smokes;
  final bool drinks;

  _ProfileData({
    required this.firstName,
    required this.lastName,
    required this.description,
    required this.age,
    required this.city,
    required this.photos,
    required this.smokes,
    required this.drinks,
  });
}

// Modal usage from chats
Future<void> showUserProfileDialog(BuildContext context, {required String userId, required String userName}) async {
  await showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black54,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: _UserProfileDialog(userId: userId, userName: userName),
    ),
  );
}

class _UserProfileDialog extends StatefulWidget {
  final String userId;
  final String userName;
  const _UserProfileDialog({required this.userId, required this.userName});

  @override
  State<_UserProfileDialog> createState() => _UserProfileDialogState();
}

class _UserProfileDialogState extends State<_UserProfileDialog> {
  bool _loading = true;
  _ProfileData? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    await Future.delayed(const Duration(milliseconds: 200));
    _data = _ProfileData(
      firstName: widget.userName.split(' ').first,
      lastName: widget.userName.contains(' ') ? widget.userName.split(' ').sublist(1).join(' ') : '',
      description: 'Люблю путешествия, кофе и долгие прогулки. Открыт к знакомствам и интересным беседам.',
      age: 27,
      city: 'Москва',
      photos: [
        'https://images.unsplash.com/photo-1544005313-94ddf0286df2?q=80&w=1200&auto=format&fit=crop',
        'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?q=80&w=1200&auto=format&fit=crop',
        'https://images.unsplash.com/photo-1517841905240-472988babdf9?q=80&w=1200&auto=format&fit=crop',
      ],
      smokes: false,
      drinks: true,
    );
    if (!mounted) return;
    setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 720,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            // Ограничиваем высоту диалога, чтобы при переполнении включался скролл
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: _loading
              ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: primaryColor)))
              : _error != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _load, child: const Text('Повторить')),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header row with avatar, name and close
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [primaryColor, secondaryColor],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: primaryColor.withOpacity(0.25),
                                    blurRadius: 14,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  ("${_data!.firstName} ${_data!.lastName}").trim().isNotEmpty ? ("${_data!.firstName} ${_data!.lastName}")[0] : '?',
                                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "${_data!.firstName} ${_data!.lastName}".trim(),
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: gray900),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 8,
                                    children: [
                                      Row(mainAxisSize: MainAxisSize.min, children: const [Icon(Icons.cake, size: 18, color: gray600), SizedBox(width: 6)]),
                                      Text('${_data!.age} лет', style: const TextStyle(color: gray600)),
                                      const SizedBox(width: 12),
                                      Row(mainAxisSize: MainAxisSize.min, children: const [Icon(Icons.location_on, size: 18, color: gray600), SizedBox(width: 6)]),
                                      Text(_data!.city, style: const TextStyle(color: gray600)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close, color: gray600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // Photos first
                        const Text('Фотографии', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                        const SizedBox(height: 12),
                        _photosGrid(_data!.photos),
                        const SizedBox(height: 16),
                        // Stances next
                        const Text('Жизненная позиция', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _stance('Курит', _data!.smokes),
                            _stance('Пьёт', _data!.drinks),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // About last
                        const Text('О себе', style: TextStyle(fontWeight: FontWeight.w700, color: gray900)),
                        const SizedBox(height: 8),
                        Text(_data!.description, style: const TextStyle(color: gray600, height: 1.5)),
                      ],
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stance(String label, bool value) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label, style: const TextStyle(color: gray600)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (value ? primaryColor : Colors.grey).withOpacity(0.1),
            border: Border.all(color: (value ? primaryColor : Colors.grey).withOpacity(0.4)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(value ? 'Да' : 'Нет', style: TextStyle(color: value ? primaryColor : Colors.grey.shade700, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _photosGrid(List<String> urls) {
    if (urls.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: const Text('Нет фотографий', style: TextStyle(color: gray600)),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount;
        if (width > 640) {
          crossAxisCount = 3;
        } else if (width > 420) {
          crossAxisCount = 2;
        } else {
          crossAxisCount = 1;
        }
        const spacing = 12.0;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 1.2,
          ),
          itemCount: urls.length,
          itemBuilder: (context, index) {
            final url = urls[index];
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Ink.image(
                  image: NetworkImage(url),
                  fit: BoxFit.cover,
                  child: InkWell(onTap: () {}),
                ),
              ),
            );
          },
        );
      },
    );
  }
}


