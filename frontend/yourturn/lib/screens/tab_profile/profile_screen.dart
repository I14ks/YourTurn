// lib/screens/tab_profile/profile_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';

// Константы цветов (соответствуют auth экранам)
const Color primaryColor = Color(0xFFFF2969); // Deep Pink
const Color secondaryColor = Color(0xFFFFAC3D); // Orange/Yellow
const Color borderColor = Color(0xFFEAEAEA); // Light Gray
const Color inputColor = Color(0xFFF7F7F7); // Very Light Gray
const Color gray900 = Color(0xFF1F2937);
const Color gray600 = Color(0xFF4B5563);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isLoadingProfile = true;
  bool _isUploadingPhoto = false;
  String? _errorMessage;
  User? _currentUser;
  String? _imageUrl;
  File? _localImageFile;

  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _bioController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  // Начальные значения для сравнения
  late String _initialName;
  late String _initialSurname;
  late String _initialBio;
  late String _initialPhone;
  late String _initialEmail;

  @override
  void initState() {
    super.initState();
    _initialName = '';
    _initialSurname = '';
    _initialBio = '';
    _initialPhone = '';
    _initialEmail = '';
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoadingProfile = true;
      _errorMessage = null;
    });

    try {
      final user = await ApiService.getCurrentUser();
      setState(() {
        _currentUser = user;
        _nameController.text = user.firstName;
        _surnameController.text = user.lastName;
        _bioController.text = user.description ?? '';
        _phoneController.text = user.phone ?? '';
        _emailController.text = user.email ?? '';
        _imageUrl = user.imageUrl;

        // Сохраняем начальные значения
        _initialName = user.firstName;
        _initialSurname = user.lastName;
        _initialBio = user.description ?? '';
        _initialPhone = user.phone ?? '';
        _initialEmail = user.email ?? '';

        _isLoadingProfile = false;
      });

      // Добавляем слушатели для отслеживания изменений
      _nameController.addListener(_onFieldChanged);
      _surnameController.addListener(_onFieldChanged);
      _bioController.addListener(_onFieldChanged);
      _phoneController.addListener(_onFieldChanged);
      _emailController.addListener(_onFieldChanged);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoadingProfile = false;
      });
    }
  }

  void _onFieldChanged() {
    // Проверяем, есть ли изменения
    if (mounted) {
      setState(() {});
    }
  }

  bool _hasChanges() {
    return _nameController.text.trim() != _initialName ||
        _surnameController.text.trim() != _initialSurname ||
        _bioController.text.trim() != _initialBio ||
        _phoneController.text.trim() != _initialPhone ||
        _emailController.text.trim() != _initialEmail ||
        _localImageFile != null;
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _localImageFile = File(image.path);
        });

        // Автоматически загружаем фото
        await _uploadPhoto();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка выбора изображения: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showImageSourceDialog() async {
    if (!mounted) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Выберите источник',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: gray900,
                  ),
                ),
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Row(
                    children: [
                      // Галерея
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            _pickImage(ImageSource.gallery);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            decoration: BoxDecoration(
                              color: inputColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor, width: 1),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.photo_library,
                                    color: primaryColor,
                                    size: 48,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Галерея',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: gray900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Камера
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            _pickImage(ImageSource.camera);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            decoration: BoxDecoration(
                              color: inputColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor, width: 1),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: secondaryColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: secondaryColor,
                                    size: 48,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Камера',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: gray900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _uploadPhoto() async {
    if (_localImageFile == null) return;

    setState(() {
      _isUploadingPhoto = true;
    });

    try {
      final imageUrl = await ApiService.uploadPhoto(_localImageFile!);
      
      if (mounted) {
        // Сначала устанавливаем новый URL, чтобы фото сразу отобразилось
        setState(() {
          _imageUrl = imageUrl;
        });

        // Обновляем профиль с новым URL изображения
        final updatedUser = await ApiService.updateProfile({'imageUrl': imageUrl});
        
        if (mounted) {
          setState(() {
            _currentUser = updatedUser;
            _imageUrl = updatedUser.imageUrl;
            // Очищаем локальный файл только после успешной загрузки и обновления профиля
            _localImageFile = null;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Фото успешно загружено!'),
              backgroundColor: primaryColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // При ошибке оставляем локальный файл, чтобы пользователь мог попробовать снова
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка загрузки фото: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onFieldChanged);
    _surnameController.removeListener(_onFieldChanged);
    _bioController.removeListener(_onFieldChanged);
    _phoneController.removeListener(_onFieldChanged);
    _emailController.removeListener(_onFieldChanged);
    _nameController.dispose();
    _surnameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      try {
        final profileData = <String, dynamic>{
          'firstName': _nameController.text.trim(),
          'lastName': _surnameController.text.trim(),
          'description': _bioController.text.trim(),
          'phone': _phoneController.text.trim(),
          'email': _emailController.text.trim(),
        };

        final updatedUser = await ApiService.updateProfile(profileData);

        if (mounted) {
          // Обновляем начальные значения после успешного сохранения
          setState(() {
            _currentUser = updatedUser;
            _initialName = updatedUser.firstName;
            _initialSurname = updatedUser.lastName;
            _initialBio = updatedUser.description ?? '';
            _initialPhone = updatedUser.phone ?? '';
            _initialEmail = updatedUser.email ?? '';
            _imageUrl = updatedUser.imageUrl;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Профиль успешно сохранен!'),
              backgroundColor: primaryColor,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _errorMessage = e.toString().replaceFirst('Exception: ', '');
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка: ${e.toString().replaceFirst('Exception: ', '')}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  Widget _buildStyledTextField({
    required String labelText,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labelText,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: gray900,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          enabled: !_isLoading,
          style: const TextStyle(color: gray900, fontSize: 14),
          onChanged: (_) {
            // Отслеживание изменений для обновления UI
            if (mounted) {
              setState(() {});
            }
          },
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            filled: true,
            fillColor: inputColor,
            hintText: 'Введите $labelText',
            hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.0),
              borderSide: const BorderSide(color: borderColor, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.0),
              borderSide: const BorderSide(color: primaryColor, width: 2.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGradientButton({required String text, VoidCallback? onPressed, required bool isLoading, EdgeInsets? margin}) {
    return Container(
      height: 48,
      margin: margin ?? const EdgeInsets.only(top: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8.0),
        gradient: onPressed == null
            ? null
            : const LinearGradient(
                colors: [primaryColor, secondaryColor],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
        color: onPressed == null ? Colors.grey.shade400 : null,
        boxShadow: onPressed == null ? null : [
          BoxShadow(
            color: primaryColor.withOpacity(0.3),
            spreadRadius: 2,
            blurRadius: 10,
            offset: const Offset(0, 4)
          ),
        ]
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8.0),
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                  )
                : Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
      return const Center(
        child: CircularProgressIndicator(
          color: primaryColor,
        ),
      );
    }

    if (_errorMessage != null && _currentUser == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _buildGradientButton(
              text: 'Повторить',
              onPressed: _loadProfile,
              isLoading: false,
              margin: EdgeInsets.zero,
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Заголовок
            const Text(
              'Мой профиль',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: gray900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Управляйте своей информацией и настройками',
              style: TextStyle(
                fontSize: 14,
                color: gray600,
              ),
            ),
            const SizedBox(height: 32),

            // Контейнер с формой
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Блок с фото
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: _imageUrl == null || _imageUrl!.isEmpty
                                ? const LinearGradient(
                                    colors: [primaryColor, secondaryColor],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                            boxShadow: [
                              BoxShadow(
                                color: primaryColor.withOpacity(0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: _localImageFile != null
                              ? ClipOval(
                                  child: Image.file(
                                    _localImageFile!,
                                    fit: BoxFit.cover,
                                    width: 120,
                                    height: 120,
                                  ),
                                )
                              : _imageUrl != null && _imageUrl!.isNotEmpty
                                  ? ClipOval(
                                      child: CachedNetworkImage(
                                        imageUrl: _imageUrl!,
                                        fit: BoxFit.cover,
                                        width: 120,
                                        height: 120,
                                        placeholder: (context, url) => Container(
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              colors: [primaryColor, secondaryColor],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          child: const Center(
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        ),
                                        errorWidget: (context, url, error) => Container(
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              colors: [primaryColor, secondaryColor],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.person,
                                            size: 60,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person,
                                      size: 60,
                                      color: Colors.white,
                                    ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: _isUploadingPhoto
                                ? const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                                    onPressed: _isUploadingPhoto ? null : _showImageSourceDialog,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Поля для редактирования
                  _buildStyledTextField(
                    labelText: 'Имя',
                    controller: _nameController,
                  ),
                  const SizedBox(height: 16),

                  _buildStyledTextField(
                    labelText: 'Фамилия',
                    controller: _surnameController,
                  ),
                  const SizedBox(height: 16),

                  _buildStyledTextField(
                    labelText: 'О себе',
                    controller: _bioController,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 16),

                  _buildStyledTextField(
                    labelText: 'Телефон',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),

                  _buildStyledTextField(
                    labelText: 'Email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                  ),

                  // Кнопка сохранения (показывается только если есть изменения)
                  if (_hasChanges())
                    _buildGradientButton(
                      text: 'Сохранить изменения',
                      onPressed: _isLoading ? null : _saveProfile,
                      isLoading: _isLoading,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

