import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _nameController = TextEditingController();
  final _ratingController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ratingController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ratingText = _ratingController.text.trim();
    int? rating;
    if (ratingText.isNotEmpty) {
      rating = int.tryParse(ratingText);
      if (rating == null || rating < 100 || rating > 4000) {
        _showMessage('Reyting 100 ile 4000 arasında bir sayı olmalıdır.');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await context.read<PomodoroController>().finishOnboarding(
        _nameController.text.trim(),
        rating,
      );
    } on AppException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Profil oluşturulamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: -140,
            right: -100,
            child: Container(
              width: 330,
              height: 330,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.coral.withValues(alpha: 0.10),
              ),
            ),
          ),
          Positioned(
            bottom: -160,
            left: -120,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.green.withValues(alpha: 0.08),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset(
                              'assets/icon/app_icon.png',
                              width: 88,
                              height: 88,
                            ),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'POMOWORK',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppTheme.coral,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Odağını ritme\ndönüştür.',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            fontSize: 46,
                            height: 1.02,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Çalışma ve molalarını planla, geçmişini gör, satranç reytingini takip et. Tüm verilerin yalnızca bu cihazda kalır.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 30),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Yerel profil',
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Bu uygulama hesap sunucusu kullanmaz; veriler SQLite ile telefonda saklanır.',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 18),
                                TextFormField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  maxLength: 80,
                                  decoration: const InputDecoration(
                                    labelText: 'Adın',
                                    hintText: 'Örn. Bayram',
                                    prefixIcon: Icon(Icons.person_outline),
                                    counterText: '',
                                  ),
                                  validator: (value) {
                                    final text = (value ?? '').trim();
                                    if (text.length < 2) {
                                      return 'En az 2 karakter girin.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _ratingController,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Satranç reytingi (isteğe bağlı)',
                                    hintText: 'Örn. 1450',
                                    prefixIcon: Icon(
                                      Icons.workspace_premium_outlined,
                                    ),
                                    helperText: 'İlk maçtan önce girilir; daha sonra maçlarla güncellenir.',
                                    helperMaxLines: 2,
                                  ),
                                  onFieldSubmitted: (_) => _start(),
                                ),
                                const SizedBox(height: 20),
                                FilledButton.icon(
                                  onPressed: _busy ? null : _start,
                                  icon: _busy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.arrow_forward),
                                  label: const Text('Başla'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FeaturePill(
                              icon: Icons.offline_bolt_outlined,
                              text: 'İnternetsiz',
                            ),
                            _FeaturePill(
                              icon: Icons.storage_outlined,
                              text: 'Yerel SQLite',
                            ),
                            _FeaturePill(
                              icon: Icons.workspace_premium_outlined,
                              text: 'Satranç reytingi',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
