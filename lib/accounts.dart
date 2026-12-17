part of 'today.dart';

class AccountPage extends StatefulWidget {
  const AccountPage(this.session, this.reload, {super.key});
  final Map<String, dynamic> session;
  final Future<void> Function()? reload;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final name = TextEditingController(),
      password = TextEditingController(),
      repeat = TextEditingController();
  bool creating = true, waiting = false, hide = true;
  String? error;
  @override
  void dispose() {
    name.dispose();
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> submit(String method) async {
    if (waiting) return;
    final login = name.text.trim();
    if (method == 'register' || method == 'login') {
      if (login.length < 2 || password.text.length < 8) {
        setState(() => error = 'Имя от 2 символов, пароль от 8');
        return;
      }
      if (creating && password.text != repeat.text) {
        setState(() => error = 'Пароли не совпадают');
        return;
      }
    }
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      await widgets.invokeMethod<void>(method, {
        'name': login,
        'password': password.text,
      });
      if (mounted) await widget.reload?.call();
    } on PlatformException catch (e) {
      if (mounted) setState(() => error = e.message ?? 'Не удалось войти');
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Не удалось открыть профиль. Перезапусти приложение.',
        );
      }
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = widget.session['name'] as String?;
    final input = OutlineInputBorder(borderRadius: BorderRadius.circular(16));
    return PopScope(
      canPop: !waiting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Аккаунт')),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: waiting,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.person_outline_rounded, size: 36),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  user ?? 'Dotwave',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 20),
                if (user == null) ...[
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: true, label: Text('Регистрация')),
                      ButtonSegment(value: false, label: Text('Вход')),
                    ],
                    selected: {creating},
                    onSelectionChanged: (v) => setState(() {
                      creating = v.single;
                      error = null;
                      repeat.clear();
                      password.clear();
                    }),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    creating
                        ? 'Локальный аккаунт сохранит текущие привычки и награды на этом телефоне. Восстановить забытый пароль нельзя.'
                        : 'Введи имя и пароль от аккаунта на этом устройстве. После выхода гостевые записи снова будут доступны.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: name,
                    maxLength: 32,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Имя',
                      counterText: '',
                      border: input,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    maxLength: 128,
                    obscureText: hide,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Пароль',
                      counterText: '',
                      helperText: 'Не менее 8 символов',
                      border: input,
                      suffixIcon: IconButton(
                        tooltip: hide ? 'Показать пароль' : 'Скрыть пароль',
                        onPressed: () => setState(() => hide = !hide),
                        icon: Icon(
                          hide
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (creating) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: repeat,
                      maxLength: 128,
                      obscureText: hide,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: 'Повтори пароль',
                        counterText: '',
                        border: input,
                      ),
                    ),
                  ],
                ] else ...[
                  Text(
                    widget.session['online'] == true
                        ? 'Вход через Google. Привычки хранятся на этом телефоне.'
                        : 'Локальный аккаунт на этом телефоне. После выхода откроется гостевой профиль.',
                    textAlign: TextAlign.center,
                  ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 18),
                if (waiting)
                  const LinearProgressIndicator()
                else
                  FilledButton(
                    onPressed: () => submit(
                      user != null
                          ? 'logout'
                          : creating
                          ? 'register'
                          : 'login',
                    ),
                    child: Text(
                      user != null
                          ? 'Выйти'
                          : creating
                          ? 'Создать аккаунт'
                          : 'Войти',
                    ),
                  ),
                if (user == null && widget.session['google'] == true) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => submit('google'),
                    child: const Text('Войти через Google'),
                  ),
                  const Text(
                    'Для Google откроется отдельный профиль. Данные хранятся на устройстве.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
