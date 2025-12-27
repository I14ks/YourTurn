import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/gestures.dart';
import 'package:yourturn/utils/app_colors.dart';
import '../../services/token_service.dart';

// Импорт RegisterScreen не требует скрытия, так как LoginScreen импортируется в main.dart напрямую.

// --- 2. КЛАСС WIDGET'а ---
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  bool _isPasswordVisible = false;

  static const String _baseUrl = 'https://api.yourturnapp.com';
  static const String _loginEndpoint = '/auth/login';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ФУНКЦИЯ ДЛЯ ВЫПОЛНЕНИЯ РЕАЛЬНОГО HTTP-ЗАПРОСА
  Future<Map<String, dynamic>> _performLoginRequest(String email, String password) async {
    final url = Uri.parse('$_baseUrl$_loginEndpoint');

    final response = await http.post(
      url,
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(<String, String>{
        'email': email,
        'password': password,
      }),
    );

    // Обязательная проверка на непустой и корректный JSON
    if (response.body.isEmpty) {
        throw Exception('Server returned an empty response.');
    }

    final Map<String, dynamic> responseBody = jsonDecode(response.body);

    if (response.statusCode == 200) {
      if (responseBody.containsKey("access_token") && responseBody.containsKey("refresh_token")) {
        return responseBody;
      }
      throw Exception('Server returned success but missing token fields.');

    } else if (response.statusCode == 401) {
      final errorMessage = responseBody['message'] ?? 'Authentication failed. Check email and password.';
      throw Exception(errorMessage);

    } else {
      throw Exception('Server error (HTTP ${response.statusCode}). Try again.');
    }
  }

  void _loginUser() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = "Пожалуйста, введите email и пароль.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _performLoginRequest(email, password);
      final accessToken = response["access_token"] as String;
      final refreshToken = response["refresh_token"] as String;
      
      // Сохраняем токены в безопасное хранилище
      await TokenService.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      
      if (mounted) {
        // --- ИСПОЛЬЗУЕМ ИМЕНОВАННЫЙ МАРШРУТ, КАК ОПРЕДЕЛЕНО В main.dart ---
        Navigator.pushReplacementNamed(context, '/home'); 
      }

    } catch (e) {
      setState(() {
        // Убираем префикс "Exception: " из сообщения об ошибке
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Widget _buildStyledTextField({
    required String labelText,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    VoidCallback? toggleVisibility,
    required bool obscureText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labelText,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1F2937), // gray-900
          ),
        ),
        const SizedBox(height: 8), // mb-2
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          style: const TextStyle(color: Colors.black), 
          decoration: InputDecoration(
            isDense: true, 
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), 
            filled: true,
            fillColor: inputColor, 
            hintText: isPassword ? '••••••••' : 'you@example.com', 
            hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.0), 
              borderSide: const BorderSide(color: borderColor, width: 1), 
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.0),
              borderSide: const BorderSide(color: primaryColor, width: 2.5), 
            ),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(
                      obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      color: const Color(0xFF9CA3AF), 
                    ),
                    onPressed: toggleVisibility,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  Widget _buildAppLogo() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.favorite, 
          color: primaryColor, 
          size: 32,
        ),
        const SizedBox(width: 8),
        ShaderMask(
          shaderCallback: (Rect bounds) {
            return const LinearGradient(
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

  @override
  Widget build(BuildContext context) {
    
    final backgroundGradient = LinearGradient(
      begin: Alignment.topLeft, 
      end: Alignment.bottomRight, 
      colors: const [
        Colors.white, 
        pageStartColor, 
        pageEndColor
      ],
      stops: const [0.0, 0.5, 1.0], 
    );

    return Scaffold(
      // Устанавливаем цвет фона Scaffold в белый, чтобы градиент был виден корректно
      backgroundColor: Colors.white, 
      body: Container(
        decoration: BoxDecoration(
          gradient: backgroundGradient,
        ),
        child: Column(
          children: [
            // --- НАВИГАЦИОННАЯ ПАНЕЛЬ (NAV) ---
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16), 
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor, width: 1)), 
                color: Colors.white,
              ),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Логотип YourTurn
                    _buildAppLogo(), 
                  ],
                ),
              ),
            ),
            
            // --- ОСНОВНОЕ СОДЕРЖИМОЕ (Форма) ---
            Expanded(
              child: Center(
                child: SingleChildScrollView( 
                  padding: const EdgeInsets.all(32.0),
                  child: Column( 
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container( 
                        width: double.infinity,
                        constraints: const BoxConstraints(maxWidth: 400), 
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.0), 
                          border: Border.all(color: borderColor), 
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 15,
                              offset: const Offset(0, 5),
                            ), 
                          ],
                        ),
                        padding: const EdgeInsets.all(32.0), 
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Welcome Back',
                              style: TextStyle(
                                fontSize: 30, 
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1F2937), 
                              ),
                            ),
                            const SizedBox(height: 4), 
                            const Text(
                              'Sign in to your YourTurn account',
                              style: TextStyle(
                                color: Color(0xFF4B5563), 
                              ),
                            ),
                            const SizedBox(height: 32), 

                            Form(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildStyledTextField(
                                    labelText: 'Email Address', 
                                    controller: _emailController, 
                                    keyboardType: TextInputType.emailAddress,
                                    obscureText: false,
                                  ),
                                  const SizedBox(height: 24), 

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
                                  const SizedBox(height: 24), 

                                  // --- КНОПКА ВОЙТИ (Sign In) ---
                                  Container(
                                    height: 50, 
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8), 
                                      gradient: _isLoading ? null : const LinearGradient(
                                        colors: [primaryColor, secondaryColor],
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                      ),
                                      color: _isLoading ? Colors.grey : null,
                                      boxShadow: [
                                        if (!_isLoading) 
                                          BoxShadow( 
                                            color: primaryColor.withOpacity(0.2),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                      ],
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: _isLoading ? null : _loginUser,
                                        borderRadius: BorderRadius.circular(8),
                                        child: Center(
                                          child: _isLoading
                                              ? const SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                                                )
                                              : const Text(
                                                  'Sign In',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w600, 
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // --- БЛОК ССЫЛКИ НА РЕГИСТРАЦИЮ ---
                            const SizedBox(height: 32), 
                            Container(
                              padding: const EdgeInsets.only(top: 24), 
                              decoration: const BoxDecoration(
                                border: Border(top: BorderSide(color: borderColor)), 
                              ),
                              child: Center( 
                                child: RichText(
                                  text: TextSpan(
                                    text: "Don't have an account? ",
                                    style: const TextStyle(color: Color(0xFF4B5563)), 
                                    children: [
                                      TextSpan(
                                        text: 'Sign up here',
                                        style: const TextStyle(
                                          color: primaryColor, 
                                          fontWeight: FontWeight.w600, 
                                        ),
                                        recognizer: TapGestureRecognizer()
                                          ..onTap = () {
                                            // ИСПОЛЬЗУЕМ ИМЕНОВАННЫЙ МАРШРУТ '/register'
                                            Navigator.pushNamed(context, '/register');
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
                      
                      // Ссылка 'Back to Home' 
                      Padding(
                        padding: const EdgeInsets.only(top: 24.0), 
                        child: TextButton(
                          onPressed: () {
                            // ИСПОЛЬЗУЕМ ИМЕНОВАННЫЙ МАРШРУТ '/' (LandingScreen)
                            Navigator.pushNamed(context, '/');
                          },
                          child: const Text(
                            'Back to Home',
                            style: TextStyle(
                              color: primaryColor, 
                              fontSize: 14, 
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            
            // Отображение ошибки
            if (_errorMessage != null) 
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
