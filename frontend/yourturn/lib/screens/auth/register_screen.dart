import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart'; // Добавлен импорт Google Fonts
import 'package:http/http.dart' as http; // Добавлен импорт http
import 'package:yourturn/utils/app_colors.dart';
import '../../services/token_service.dart';

import 'dart:convert';

// ====================================================================
// --- КОНСТАНТЫ И ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ---
// ====================================================================

// API константы
const String _baseUrl = 'https://api.yourturnapp.com';
const String _registerEndpoint = '/auth/register';
const String _verifyEmailEndpoint = '/auth/verify-email';

// Стили константы
const TextStyle _labelTextStyle = TextStyle(
  color: Color(0xFF1F2937),
  fontSize: 14,
  fontWeight: FontWeight.w600,
);

const TextStyle _inputTextStyle = TextStyle(
  color: Color(0xFF1F2937),
  fontSize: 14,
);

const TextStyle _hintTextStyle = TextStyle(
  color: Color(0xFF9CA3AF),
  fontSize: 14,
);

const TextStyle _errorTextStyle = TextStyle(
  color: Colors.red,
  fontSize: 14,
  fontWeight: FontWeight.w500,
);

// Вспомогательная функция для обработки ошибок из Exception
String _extractExceptionMessage(dynamic error) {
  return error.toString().replaceFirst('Exception: ', '');
}

// Общий виджет логотипа приложения
Widget _buildAppLogo() {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        Icons.favorite,
        size: 32,
        color: primaryColor,
      ),
      const SizedBox(width: 8),
        ShaderMask(
          shaderCallback: (Rect bounds) {
            return LinearGradient(
              colors: [primaryColor, secondaryColor],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ).createShader(bounds);
          },
        child: Text(
          'YourTurn',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    ],
  );
}

// Общий виджет градиентной кнопки
Widget _buildGradientButton({
  required String text,
  VoidCallback? onPressed,
  required bool isLoading,
}) {
  return Container(
    height: 48,
    margin: const EdgeInsets.only(top: 24),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8.0),
      gradient: onPressed == null
          ? null
          : LinearGradient(
              colors: [primaryColor, secondaryColor],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
      color: onPressed == null ? Colors.grey.shade400 : null,
      boxShadow: onPressed == null
          ? null
          : [
              BoxShadow(
                color: primaryColor.withOpacity(0.3),
                spreadRadius: 2,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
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
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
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

// ====================================================================
// --- 1. КЛАСС WIDGET'а РЕГИСТРАЦИИ (RegisterScreen) ---
// ====================================================================
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _emailController = TextEditingController(text: ''); // Для примера
  final _passwordController = TextEditingController(text: ''); // Для примера
  final _ageController = TextEditingController();
  String _seekingValue = 'women';
  final _confirmPasswordController = TextEditingController(text: ''); // Для примера

  bool _isLoading = false;
  String? _errorMessage;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _ageController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ФУНКЦИЯ ДЛЯ ВЫПОЛНЕНИЯ РЕАЛЬНОГО HTTP-ЗАПРОСА РЕГИСТРАЦИИ
  Future<Map<String, dynamic>> _performRegisterRequest(Map<String, dynamic> userData) async {
    final url = Uri.parse('$_baseUrl$_registerEndpoint');

    final response = await http.post(
      url,
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(userData),
    );

    // Обязательная проверка на непустой и корректный JSON
    if (response.body.isEmpty) {
        throw Exception('Server returned an empty response.');
    }

    final Map<String, dynamic> responseBody = jsonDecode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      if (responseBody.containsKey("access_token") && responseBody.containsKey("refresh_token")) {
        return responseBody;
      }
      throw Exception('Server returned success but missing token fields.');

    } else if (response.statusCode == 400 || response.statusCode == 409) {
      final errorMessage = responseBody['message'] ?? 'Registration failed. Please check your data.';
      throw Exception(errorMessage);

    } else {
      throw Exception('Server error (HTTP ${response.statusCode}). Try again.');
    }
  }

  void _registerUser() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty || _confirmPasswordController.text.isEmpty) {
      setState(() {
        _errorMessage = "Email и пароли являются обязательными полями.";
      });
      return;
    }

    // Проверка совпадения паролей
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() {
        _errorMessage = "Пароли не совпадают.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final userData = <String, dynamic>{
      "firstName": _nameController.text.trim(),
      "lastName": _surnameController.text.trim(),
      "email": _emailController.text.trim(),
      "password": _passwordController.text,
    };

    // Добавляем опциональные поля, если они заполнены
    if (_ageController.text.isNotEmpty) {
      userData["age"] = int.tryParse(_ageController.text.trim()) ?? 0;
    }
    if (_seekingValue.isNotEmpty) {
      userData["seeking"] = _seekingValue;
    }

    try {
      final response = await _performRegisterRequest(userData);

      if (response.containsKey("access_token")) {
        // Сохраняем токены при регистрации
        final accessToken = response["access_token"] as String;
        final refreshToken = response["refresh_token"] as String;
        await TokenService.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );
        
        // Успешная регистрация, переходим на экран подтверждения
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => EmailVerificationScreen(email: userData['email'] as String)),
          );
        }

      } else if (response.containsKey("message")) {
        setState(() {
          _errorMessage = response["message"] as String;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = _extractExceptionMessage(e);
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // ВИДЖЕТ ВВОДА (остался без изменений)
  Widget _buildStyledTextField({
    required String labelText,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    VoidCallback? toggleVisibility,
    required bool obscureText,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labelText,
          style: _labelTextStyle,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          inputFormatters: inputFormatters,
          style: _inputTextStyle,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            filled: true,
            fillColor: inputColor,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide(color: primaryColor.withOpacity(0.5), width: 2.0),
            ),
            hintText: isPassword ? '••••••••' : 'Введите $labelText',
            hintStyle: _hintTextStyle,
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(
                      obscureText ? Icons.visibility_off : Icons.visibility,
                      color: const Color(0xFF9CA3AF),
                      size: 20,
                    ),
                    onPressed: toggleVisibility,
                  )
                : null,
          ),
        ),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);

    return Scaffold(
      // 1. НАВИГАЦИОННАЯ ПАНЕЛЬ С ЛОГОТИПОМ
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6), width: 1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildAppLogo(), // Статичный логотип
                // Кнопка входа
                TextButton(
                  onPressed: () {
                    // Используем именованный маршрут
                    Navigator.pushNamed(context, '/login'); 
                  },
                  child: Text(
                    'Sign In',
                    style: TextStyle(color: primaryColor, fontWeight: FontWeight.w600),
                  ),
                )
              ],
            ),
          ),
        ),
      ),

      // 2. ФОН И ФОРМА РЕГИСТРАЦИИ
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              pageStartColor,
              pageEndColor,
            ],
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 48.0),
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(32.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 2,
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                        border: Border.all(color: const Color(0xFFF3F4F6), width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Create Account',
                            style: TextStyle(
                              color: Color(0xFF1F2937),
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Join YourTurn and find your perfect match',
                            style: TextStyle(
                              color: Color(0xFF4B5563),
                              fontSize: 16,
                              ),
                          ),
                          const SizedBox(height: 32),

                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 15),
                              child: Text(
                                _errorMessage!,
                                style: _errorTextStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),

                          // БЛОК: Имя и Фамилия
                          Row(
                            children: [
                              Expanded(child: _buildStyledTextField(labelText: 'First Name', controller: _nameController, obscureText: false)),
                              const SizedBox(width: 16),
                              Expanded(child: _buildStyledTextField(labelText: 'Last Name', controller: _surnameController, obscureText: false)),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // БЛОК: Email
                          _buildStyledTextField(labelText: 'Email Address', controller: _emailController, keyboardType: TextInputType.emailAddress, obscureText: false),
                          const SizedBox(height: 16),

                          // БЛОК: Age и Seeking
                          Row(
                            children: [
                              Expanded(
                                child: _buildStyledTextField(
                                    labelText: 'Age',
                                    controller: _ageController,
                                    keyboardType: TextInputType.number,
                                    obscureText: false,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Seeking',
                                      style: _labelTextStyle,
                                    ),
                                    const SizedBox(height: 8),
                                    DropdownButtonFormField<String>(
                                      initialValue: _seekingValue,
                                      isDense: true,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        filled: true,
                                        fillColor: inputColor,
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: primaryColor.withOpacity(0.5), width: 2.0),
                                        ),
                                      ),
                                      style: _inputTextStyle,
                                      dropdownColor: Colors.white,
                                      iconEnabledColor: const Color(0xFF1F2937),
                                      items: const [
                                        DropdownMenuItem(value: 'women', child: Text('Women')),
                                        DropdownMenuItem(value: 'men', child: Text('Men')),
                                        DropdownMenuItem(value: 'both', child: Text('Everyone')),
                                      ],
                                      onChanged: (String? newValue) {
                                        setState(() {
                                          _seekingValue = newValue!;
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // БЛОК: Password
                          _buildStyledTextField(
                            labelText: 'Password',
                            controller: _passwordController,
                            isPassword: true,
                            obscureText: !_isPasswordVisible,
                            toggleVisibility: () {
                              setState(() {
                                _isPasswordVisible = !_isPasswordVisible;
                              });
                            },
                          ),
                          const SizedBox(height: 16),

                          // БЛОК: Confirm Password
                          _buildStyledTextField(
                            labelText: 'Confirm Password',
                            controller: _confirmPasswordController,
                            isPassword: true,
                            obscureText: !_isConfirmPasswordVisible,
                            toggleVisibility: () {
                              setState(() {
                                _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                              });
                            },
                          ),
                          // КНОПКА: Create Account
                          _buildGradientButton(
                            text: 'Create Account',
                            onPressed: _isLoading ? null : _registerUser,
                            isLoading: _isLoading,
                          ),

                          // БЛОК: Ссылка на Вход (Sign In)
                          Container(
                            margin: const EdgeInsets.only(top: 32),
                            padding: const EdgeInsets.only(top: 24),
                            decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: Color(0xFFF3F4F6), width: 1)),
                            ),
                            child: Center(
                              child: RichText(
                                text: TextSpan(
                                  text: 'Already have an account? ',
                                  style: const TextStyle(
                                    color: Color(0xFF4B5563), // Серый цвет для обычного текста
                                    fontSize: 14,
                                    fontFamily: 'Inter',
                                  ),
                                  children: [
                                    TextSpan(
                                      text: 'Sign in here',
                                      style: TextStyle(
                                        color: primaryColor,
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline,
                                        decorationColor: primaryColor,
                                      ),
                                      recognizer: TapGestureRecognizer()
                                        ..onTap = () {
                                          // НАВИГАЦИЯ НА LOGIN_SCREEN
                                          Navigator.pushNamed(context, '/login');
                                        },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Ссылка 'Back to Home' (эталонная кнопка)
                    Padding(
                      padding: const EdgeInsets.only(top: 24.0),
                      child: TextButton(
                        onPressed: () {
                          // НАВИГАЦИЯ НА LANDING_SCREEN
                          Navigator.pushNamed(context, '/');
                        },
                        child: Text(
                          'Back to Home',
                          style: TextStyle(
                            color: primaryColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w500, // Средняя толщина
                            decoration: TextDecoration.underline // С подчеркиванием
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ====================================================================
// --- 2. ЭКРАН ПОДТВЕРЖДЕНИЯ EMAIL (EmailVerificationScreen) ---
// ====================================================================
class EmailVerificationScreen extends StatefulWidget {
  final String email;

  const EmailVerificationScreen({super.key, required this.email});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _performEmailVerification(String code) async {
    final url = Uri.parse('$_baseUrl$_verifyEmailEndpoint');

    final response = await http.post(
      url,
      headers: const <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': widget.email,
        'code': code,
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return;
    }

    if (response.statusCode == 400 || response.statusCode == 404) {
      throw Exception(
        _extractErrorMessage(
          response,
          fallback: "Неверный код подтверждения. Пожалуйста, попробуйте снова.",
        ),
      );
    }

    throw Exception(
      _extractErrorMessage(
        response,
        fallback: "Не удалось подтвердить email. Попробуйте снова позже.",
      ),
    );
  }

  String _extractErrorMessage(http.Response response, {required String fallback}) {
    if (response.body.isEmpty) {
      return fallback;
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'] ?? decoded['error'];
        if (message is String && message.isNotEmpty) {
          return message;
        }
      } else if (decoded is String && decoded.isNotEmpty) {
        return decoded;
      }
    } catch (_) {
      // Игнорируем ошибки парсинга и возвращаем fallback
    }
    return fallback;
  }

  void _verifyCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty || code.length != 6) {
      setState(() {
        _errorMessage = "Пожалуйста, введите 6-значный код.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _performEmailVerification(code);
      if (!mounted) return;

      Navigator.pushReplacementNamed(context, '/login'); 
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email успешно подтвержден. Вы можете войти.'))
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _extractExceptionMessage(e);
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }


  // ВИДЖЕТ ПОЛЯ ВВОДА КОДА (остался без изменений)
  Widget _buildCodeInputField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Verification Code (6 digits)',
          style: _labelTextStyle,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _codeController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          style: const TextStyle(
            color: Color(0xFF1F2937),
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 8.0,
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            filled: true,
            fillColor: inputColor,
            counterText: '',
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide(color: primaryColor.withOpacity(0.5), width: 2.0),
            ),
            hintText: '_ _ _ _ _ _',
            hintStyle: TextStyle(color: const Color(0xFF9CA3AF).withOpacity(0.5), fontSize: 18, letterSpacing: 8.0),
          ),
        ),
      ],
    );
  }
  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _buildAppLogo(), 
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 24.0, 
        centerTitle: false, 
        automaticallyImplyLeading: false, 
        iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: const Color(0xFFF3F4F6),
            height: 1.0,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              pageStartColor,
              pageEndColor,
            ],
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 48.0),
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container( // Контейнер формы
                      padding: const EdgeInsets.all(32.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 2,
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                        border: Border.all(color: const Color(0xFFF3F4F6), width: 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Center(
                            child: ShaderMask(
                              shaderCallback: (Rect bounds) {
                                return LinearGradient(
                                  colors: [primaryColor, secondaryColor],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ).createShader(bounds);
                              },
                              child: const Icon(
                                Icons.mark_email_read,
                                size: 64,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Verification Email Sent',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),

                          // Блок текста с email и упоминанием спама
                          RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: const TextStyle(fontSize: 14, color: Color(0xFF4B5563), height: 1.4, fontFamily: 'Inter'),
                              children: [
                                const TextSpan(
                                  text: 'We sent a 6-digit code to ',
                                ),
                                TextSpan(
                                  text: widget.email,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const TextSpan(
                                  text: '. Please check your inbox (and spam folder) to find the code.',
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 30),

                          // Поле для ввода кода
                          _buildCodeInputField(),

                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 15),
                              child: Text(
                                _errorMessage!,
                                style: _errorTextStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),

                          // Кнопка подтверждения
                          _buildGradientButton(
                            text: 'Verify Code',
                            onPressed: _isLoading ? null : _verifyCode,
                            isLoading: _isLoading,
                          ),

                          // Ссылка для повторной отправки
                          Padding(
                            padding: const EdgeInsets.only(top: 24.0),
                            child: Center(
                              child: TextButton(
                                onPressed: _isLoading ? null : () {
                                  // ИМИТАЦИЯ ОТПРАВКИ КОДА ПОВТОРНО
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Verification code resent!'))
                                  );
                                },
                                child: Text(
                                  'Resend Code',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // НОВАЯ КНОПКА: Вернуться к регистрации (Стиль как у Back to Home)
                    Padding(
                      padding: const EdgeInsets.only(top: 24.0),
                      child: TextButton(
                        onPressed: () {
                           // НАВИГАЦИЯ НА REGISTER_SCREEN (возврат с сохранением данных)
                          Navigator.pop(context); 
                        },
                        child: Text(
                          'Back to Registration',
                          style: TextStyle(
                            // Стили, скопированные с 'Back to Home' на RegisterScreen
                            color: primaryColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w500, // Средняя толщина
                            decorationColor: primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

