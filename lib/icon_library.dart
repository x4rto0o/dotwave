part of 'today.dart';

const iconGroups = <String, List<(String, String, IconData)>>{
  'Спорт': [
    ('Бег', '🏃', Icons.directions_run_outlined),
    ('Ходьба', '🚶', Icons.directions_walk_outlined),
    ('Велосипед', '🚲', Icons.directions_bike_outlined),
    ('Силовая', '💪', Icons.fitness_center_outlined),
    ('Плавание', '🏊', Icons.pool_outlined),
    ('Йога', '🧘', Icons.self_improvement_outlined),
    ('Футбол', '⚽', Icons.sports_soccer_outlined),
    ('Теннис', '🎾', Icons.sports_tennis_outlined),
    ('Баскетбол', '🏀', Icons.sports_basketball_outlined),
    ('Поход', '🥾', Icons.hiking_outlined),
    ('Лыжи', '🎿', Icons.downhill_skiing_outlined),
    ('Тренировка', '🏋️', Icons.sports_gymnastics_outlined),
  ],
  'Здоровье': [
    ('Вода', '💧', Icons.water_drop_outlined),
    ('Сердце', '❤️', Icons.favorite_outlined),
    ('Таблетки', '💊', Icons.medication_outlined),
    ('Врач', '🩺', Icons.medical_services_outlined),
    ('Анализы', '🩸', Icons.bloodtype_outlined),
    ('Вес', '⚖️', Icons.monitor_weight_outlined),
    ('Зубы', '🪥', Icons.clean_hands_outlined),
    ('Зрение', '👁️', Icons.visibility_outlined),
    ('Давление', '🫀', Icons.monitor_heart_outlined),
    ('Прививка', '💉', Icons.vaccines_outlined),
    ('Температура', '🌡️', Icons.thermostat_outlined),
    ('Здоровье', '🏥', Icons.local_hospital_outlined),
  ],
  'Еда и напитки': [
    ('Завтрак', '🍳', Icons.egg_alt_outlined),
    ('Овощи', '🥗', Icons.grass_outlined),
    ('Фрукты', '🍎', Icons.restaurant_menu),
    ('Обед', '🍲', Icons.soup_kitchen_outlined),
    ('Кофе', '☕', Icons.coffee_outlined),
    ('Чай', '🍵', Icons.emoji_food_beverage_outlined),
    ('Выпечка', '🥐', Icons.bakery_dining_outlined),
    ('Ужин', '🍽️', Icons.restaurant_outlined),
    ('Готовка', '🧑‍🍳', Icons.outdoor_grill),
    ('Десерт', '🍨', Icons.icecream_outlined),
    ('Пицца', '🍕', Icons.local_pizza_outlined),
    ('Напитки', '🥤', Icons.local_drink_outlined),
  ],
  'Сон и отдых': [
    ('Сон', '😴', Icons.bedtime_outlined),
    ('Кровать', '🛏️', Icons.bed_outlined),
    ('Подъём', '⏰', Icons.alarm_outlined),
    ('Утро', '🌅', Icons.wb_twilight_outlined),
    ('Вечер', '🌙', Icons.nightlight_outlined),
    ('Тишина', '🤫', Icons.volume_off_outlined),
    ('Перерыв', '⏸️', Icons.pause_circle_outlined),
    ('Отпуск', '🏖️', Icons.beach_access_outlined),
    ('Релакс', '🛋️', Icons.weekend_outlined),
    ('Дыхание', '🌬️', Icons.air_outlined),
    ('Ванна', '🛁', Icons.bathtub_outlined),
    ('Баланс', '☯️', Icons.balance_outlined),
  ],
  'Учёба': [
    ('Книга', '📚', Icons.menu_book_outlined),
    ('Школа', '🎓', Icons.school_outlined),
    ('Языки', '🌐', Icons.language_outlined),
    ('Письмо', '✍️', Icons.edit_outlined),
    ('Словарь', '📖', Icons.translate_outlined),
    ('Конспект', '📓', Icons.note_alt_outlined),
    ('Наука', '🧪', Icons.science_outlined),
    ('Математика', '🧮', Icons.calculate_outlined),
    ('Исследование', '🔬', Icons.biotech_outlined),
    ('Идея', '💡', Icons.lightbulb_outlined),
    ('Лекция', '👩‍🏫', Icons.co_present_outlined),
    ('Экзамен', '📝', Icons.quiz_outlined),
  ],
  'Работа': [
    ('Дело', '💼', Icons.work_outlined),
    ('Задачи', '📋', Icons.checklist_outlined),
    ('План', '📅', Icons.calendar_month_outlined),
    ('Код', '💻', Icons.code_outlined),
    ('Фокус', '🎯', Icons.track_changes_outlined),
    ('Таймер', '⏱️', Icons.timer_outlined),
    ('Почта', '📧', Icons.mail_outlined),
    ('Встреча', '🤝', Icons.handshake_outlined),
    ('Проект', '📂', Icons.folder_outlined),
    ('Отчёт', '📈', Icons.trending_up_outlined),
    ('Звонок', '📞', Icons.call_outlined),
    ('Срок', '⌛', Icons.hourglass_bottom_outlined),
  ],
  'Дом': [
    ('Дом', '🏠', Icons.home_outlined),
    ('Уборка', '🧹', Icons.cleaning_services_outlined),
    ('Стирка', '🧺', Icons.local_laundry_service_outlined),
    ('Посуда', '🧽', Icons.wash_outlined),
    ('Ремонт', '🔧', Icons.build_outlined),
    ('Мусор', '🗑️', Icons.delete_outlined),
    ('Растения', '🪴', Icons.yard_outlined),
    ('Покупки', '🛒', Icons.shopping_cart_outlined),
    ('Кухня', '🍴', Icons.kitchen_outlined),
    ('Порядок', '📦', Icons.inventory_2_outlined),
    ('Ключи', '🔑', Icons.key_outlined),
    ('Полив', '🚿', Icons.shower_outlined),
  ],
  'Финансы': [
    ('Накопления', '🐷', Icons.savings_outlined),
    ('Кошелёк', '👛', Icons.account_balance_wallet_outlined),
    ('Деньги', '💵', Icons.payments_outlined),
    ('Банк', '🏦', Icons.account_balance_outlined),
    ('Карта', '💳', Icons.credit_card_outlined),
    ('Бюджет', '📊', Icons.pie_chart_rounded),
    ('Счета', '🧾', Icons.receipt_long_outlined),
    ('Скидка', '🏷️', Icons.sell_outlined),
    ('Инвестиции', '📉', Icons.candlestick_chart_outlined),
    ('Подарок', '🎁', Icons.redeem_outlined),
    ('Обмен', '💱', Icons.currency_exchange_outlined),
    ('Магазин', '🛍️', Icons.storefront_outlined),
  ],
  'Творчество': [
    ('Рисование', '🎨', Icons.palette_outlined),
    ('Музыка', '🎵', Icons.music_note_outlined),
    ('Вокал', '🎤', Icons.mic_outlined),
    ('Пианино', '🎹', Icons.piano_outlined),
    ('Фотография', '📷', Icons.photo_camera_outlined),
    ('Кино', '🎬', Icons.movie_outlined),
    ('Кисть', '🖌️', Icons.brush_outlined),
    ('Дизайн', '📐', Icons.architecture_outlined),
    ('Видеосъёмка', '📹', Icons.videocam_outlined),
    ('Подкаст', '🎙️', Icons.podcasts_outlined),
    ('Театр', '🎭', Icons.theater_comedy_outlined),
    ('Рукоделие', '🧶', Icons.content_cut_outlined),
  ],
  'Общение': [
    ('Семья', '👪', Icons.family_restroom_outlined),
    ('Друзья', '🫂', Icons.groups_outlined),
    ('Разговор', '💬', Icons.chat_bubble_outlined),
    ('Любовь', '💕', Icons.favorite_border_outlined),
    ('Ребёнок', '👶', Icons.child_care_outlined),
    ('Письма', '💌', Icons.mark_email_read_outlined),
    ('Помощь', '🤲', Icons.volunteer_activism_outlined),
    ('Отношения', '👥', Icons.people_outlined),
    ('Улыбка', '😊', Icons.sentiment_satisfied_outlined),
    ('Праздник', '🎉', Icons.celebration_outlined),
    ('Сообщество', '🌍', Icons.public_outlined),
    ('Свидание', '🌹', Icons.local_florist_outlined),
  ],
  'Природа': [
    ('Рост', '🌱', Icons.spa_outlined),
    ('Солнце', '☀️', Icons.wb_sunny_outlined),
    ('Лес', '🌲', Icons.forest_outlined),
    ('Парк', '🌳', Icons.park_outlined),
    ('Горы', '⛰️', Icons.terrain_outlined),
    ('Море', '🌊', Icons.waves_outlined),
    ('Дождь', '🌧️', Icons.water_outlined),
    ('Снег', '❄️', Icons.ac_unit_outlined),
    ('Питомцы', '🐾', Icons.pets_outlined),
    ('Птицы', '🐦', Icons.flutter_dash_outlined),
    ('Пчёлы', '🐝', Icons.hive_outlined),
    ('Кемпинг', '⛺', Icons.cabin_outlined),
  ],
  'Поездки': [
    ('Авто', '🚗', Icons.directions_car_outlined),
    ('Автобус', '🚌', Icons.directions_bus_outlined),
    ('Поезд', '🚆', Icons.train_outlined),
    ('Метро', '🚇', Icons.subway_outlined),
    ('Самолёт', '✈️', Icons.flight_outlined),
    ('Корабль', '🚢', Icons.directions_boat_outlined),
    ('Самокат', '🛴', Icons.electric_scooter_outlined),
    ('Мотоцикл', '🏍️', Icons.two_wheeler_outlined),
    ('Маршрут', '🗺️', Icons.map_outlined),
    ('Место', '📍', Icons.location_on_outlined),
    ('Компас', '🧭', Icons.explore_outlined),
    ('Багаж', '🧳', Icons.luggage_outlined),
  ],
  'Технологии': [
    ('Телефон', '📱', Icons.smartphone_outlined),
    ('Компьютер', '🖥️', Icons.desktop_windows_outlined),
    ('Наушники', '🎧', Icons.headphones_outlined),
    ('Игры', '🎮', Icons.sports_esports_outlined),
    ('Интернет', '📶', Icons.wifi_outlined),
    ('Зарядка', '🔋', Icons.battery_charging_full_outlined),
    ('Камера', '📸', Icons.camera_alt_outlined),
    ('Безопасность', '🔒', Icons.lock_outlined),
    ('Приватность', '🛡️', Icons.shield_outlined),
    ('Облако', '☁️', Icons.cloud_outlined),
    ('Робот', '🤖', Icons.smart_toy_outlined),
    ('Часы', '⌚', Icons.watch_outlined),
  ],
  'Саморазвитие': [
    ('Мечта', '⭐', Icons.star_outlined),
    ('Дневник', '📔', Icons.auto_stories_outlined),
    ('Благодарность', '🙏', Icons.diversity_1_outlined),
    ('Победа', '🏆', Icons.emoji_events_outlined),
    ('Привычка', '🔁', Icons.repeat_outlined),
    ('Энергия', '⚡', Icons.bolt_outlined),
    ('Серия', '🔥', Icons.local_fire_department_outlined),
    ('Идеи', '🧠', Icons.psychology_outlined),
    ('Настроение', '😃', Icons.mood_outlined),
    ('Уверенность', '🦸', Icons.accessibility_new_outlined),
    ('Награда', '🥇', Icons.workspace_premium_outlined),
    ('Старт', '🚀', Icons.rocket_launch_outlined),
  ],
  'Ограничения': [
    ('Без сигарет', '🚭', Icons.smoke_free_outlined),
    ('Без алкоголя', '🍷', Icons.no_drinks_outlined),
    ('Без телефона', '📴', Icons.mobile_off_outlined),
    ('Без еды', '🍔', Icons.no_food_outlined),
    ('Без сетей', '📵', Icons.phonelink_erase_outlined),
    ('Без покупок', '🛑', Icons.remove_shopping_cart_outlined),
    ('Отключиться', '🔕', Icons.notifications_off_outlined),
    ('Без ТВ', '📺', Icons.tv_off_outlined),
    ('Спокойствие', '😌', Icons.do_not_disturb_on_outlined),
    ('Без камеры', '🚫', Icons.no_photography_outlined),
    ('Без игр', '👾', Icons.block_outlined),
    ('Пауза', '⏳', Icons.hourglass_empty_outlined),
  ],
  'Символы': [
    ('Галочка', '✅', Icons.check_circle_outlined),
    ('Плюс', '➕', Icons.add_circle_outlined),
    ('Минус', '➖', Icons.remove_circle_outlined),
    ('Круг', '🟢', Icons.circle_outlined),
    ('Ромб', '💎', Icons.diamond_outlined),
    ('Флаг', '🚩', Icons.flag_outlined),
    ('Закладка', '🔖', Icons.bookmark_outlined),
    ('Бесконечность', '♾️', Icons.all_inclusive_outlined),
    ('Стрелка', '➡️', Icons.arrow_forward_outlined),
    ('Повтор', '🔄', Icons.autorenew_outlined),
    ('Пазл', '🧩', Icons.extension_outlined),
    ('Самолётик', '📨', Icons.send_outlined),
  ],
};

String vectorKey(IconData icon) => 'v:${icon.codePoint.toRadixString(16)}';
final vectorIcons = {
  for (final entry in iconGroups.values.expand((e) => e))
    vectorKey(entry.$3): entry.$3,
};

Widget habitGlyph(String key, Color color, double size) {
  final vector = vectorIcons[key];
  if (vector != null) return Icon(vector, size: size, color: color);
  return Text(
    key.startsWith('v:') ? '●' : key,
    textScaler: TextScaler.noScaling,
    style: TextStyle(fontSize: size * .86),
  );
}

Widget habitLabel(Habit h, {TextStyle? style}) {
  final icon = vectorIcons[h.icon];
  if (icon == null) {
    return Text(
      '${h.icon.startsWith("v:") ? "●" : h.icon} ${h.name}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
  return Row(
    children: [
      Icon(icon, size: 17),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          h.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ],
  );
}

class IconLibrary extends StatefulWidget {
  const IconLibrary(this.selected, this.color, {super.key});
  final String selected;
  final Color color;
  @override
  State<IconLibrary> createState() => _IconLibraryState();
}

class _IconLibraryState extends State<IconLibrary> {
  late bool vector = widget.selected.startsWith('v:');
  String filter = '';
  String group = 'Все';
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = scheme.brightness == Brightness.dark
        ? Color.lerp(widget.color, Colors.white, .45)!
        : widget.color;
    final entries = <String, List<(String, String, IconData)>>{};
    for (final e in iconGroups.entries) {
      if (group != 'Все' && group != e.key) continue;
      final matches = e.value
          .where(
            (v) => '${e.key} ${v.$1} ${v.$2}'
                .toLowerCase()
                .replaceAll('ё', 'е')
                .contains(filter),
          )
          .toList();
      if (matches.isNotEmpty) entries[e.key] = matches;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Выбор значка')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: true, label: Text('Векторные')),
                  ButtonSegment(value: false, label: Text('Эмодзи')),
                ],
                selected: {vector},
                onSelectionChanged: (v) => setState(() => vector = v.single),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Поиск по названию',
                ),
                onChanged: (v) => setState(() {
                  filter = v.toLowerCase().trim().replaceAll('ё', 'е');
                  group = 'Все';
                }),
              ),
            ),
            SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final g in ['Все', ...iconGroups.keys])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(g),
                        selected: group == g,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => group = g),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? const Center(child: Text('Ничего не найдено'))
                  : ListView.builder(
                      key: ValueKey((group, filter)),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: entries.length,
                      itemBuilder: (_, index) {
                        final section = entries.entries.elementAt(index);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                section.key,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final v in section.value)
                                  Builder(
                                    builder: (_) {
                                      final key = vector
                                          ? vectorKey(v.$3)
                                          : v.$2;
                                      return IconButton(
                                        tooltip: v.$1,
                                        onPressed: () =>
                                            Navigator.pop(context, key),
                                        style: IconButton.styleFrom(
                                          minimumSize: const Size(50, 50),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          backgroundColor:
                                              widget.selected == key
                                              ? tint.withValues(alpha: .28)
                                              : scheme.surfaceContainer,
                                        ),
                                        icon: habitGlyph(key, tint, 27),
                                      );
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
